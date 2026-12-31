-- COOP: ponte entre o jogo e o programa auxiliar de rede (coop_helper.py)
--
-- Arquivos (todos na pasta lua):
--   coop_cmd.txt     : o jogo escreve  -> comandos para o auxiliar (host / join / stop)
--   coop_status.txt  : o auxiliar escreve -> estado da conexao
--   coop_out.txt     : o jogo escreve  -> mensagem para o outro jogador
--   coop_in.txt      : o auxiliar escreve -> ultima mensagem recebida do outro jogador
--   coop_config.txt  : o jogo lembra o ultimo IP/porta digitados

local function log(msg)
  if log_rgl then log_rgl("COOP: " .. tostring(msg)) end
  -- v115: tambem em lua\coop_lua_log.txt (no teste com 2 jogos no mesmo PC os dois escrevem no mesmo rgl_log e as
  -- linhas de um somem no do outro). Comeca do zero cada vez que o jogo abre.
  if COOP_LOGF == nil then
    local okF, f = pcall(io.open, "coop_lua_log.txt", "wb")
    COOP_LOGF = (okF and f) or false
  end
  if COOP_LOGF then
    local okH, h = pcall(os.date, "%H:%M:%S")
    pcall(function() COOP_LOGF:write((okH and h or "?") .. " " .. tostring(msg) .. "\r\n"); COOP_LOGF:flush() end)
  end
end

log("main.lua v136x1 carregado (o jogador 2 cria o personagem dentro do jogo; torre de cerco: 42 h a 6 h; banquete e lordes saem do feudo tomado; guerra e paz contam o reino do outro jogador, com danos e treguas iguais nos dois PCs; lordes aliados e inimigos entram na batalha conjunta; aliados nao se ferem corpo a corpo; missoes do PC2 voltam com os grupos delas; dano e reacao do golpe certos no torneio; tropas dos jogadores nascem junto na batalha conjunta; quem entra no mundo ja sabe que o outro esta lutando; mensagem velha nao troca o dono do mundo; ataque do vassalo a um reino em paz chega a quem decide as guerras; aliados so podem ajudar; defesa de cerco conjunta; guerra e paz entre os dois reinos pelo ministro; grupos guiados com animacao; grupo em luta com um jogador travado e com o icone de luta desde o encontro; grupos perto do jogador andam sem parar, na velocidade do dono; feudo negado: aceitar, sair ou virar rei; lordes copiados nascem na cidade certa e nenhum PC assume o mundo com copias faltando; Acampar abre no 1o clique; feudos do rei vermelhos para o vassalo; cada jogador tem o seu relogio e so o dono do mundo cria grupos (copias iguais no outro PC); companheiro vassalo nos dois PCs; crash do mapa: batalhas nao sao mais encerradas duas vezes; gado do outro jogador aparece como gado; auxiliar: conexao nao cai mais quando o PC trava alguns segundos (espera 15 s; checagem do jogo em segundo plano); cavalo dos bonecos de volta como na v120i (o andar de verdade teleportava mais); torneio: Tab = sair da luta eliminado sem perder vida, a luta continua para o outro (quem entrou depois sai na hora, o dono volta no fim); versao do Lua no menu principal (languages\\..\\ui.csv); torneio: formatos das lutas por fase (64/32: 4x8 4x4 2x8; 16: 4x4 2x8 4x2 2x4; 8: 4x2 2x4 4x1 2x2; 4: 4x1 2x2 2x1; 2: 2x1) e o outro jogador entra sempre no lugar de um NPC; nocautes para passar no time perdedor 1/2/2 e da 4a fase em diante nenhum; cavalos do torneio (missao escolhida antes das armas + cavalo de treino se nao vier); arqueiros e besteiros com municao cheia e arma de tiro na mao; tela de saque da batalha conjunta abre logo; grupo removido sai da lista dos parados (sem Invalid Party ID); torneio com 2 jogadores: luta que volta ao mapa reabre o menu do torneio (proxima fase); equipamento do torneio vestido direto em cada lutador, aposta de 15 s; no recomeco da 1a fase eu volto primeiro a lista; armas da arena pelo script, 1a fase recomeca quando o outro entra, aceite automatico; entra ate a 3a fase, aposta entre as lutas, final sempre inimigos, premio -10% por fase perdida; preso por NPC 5 h; yama como na v119e (a correcao do Invalid Party ID fechava o jogo); grupos presos na agua ou parados de antes voltam a andar; preso por NPC sem tempo acelerado; acampar preso pelo outro jogador; soldados em alerta na batalha; emboscada da cidade com o outro jogador visivel; saque de vila em dupla novo: grude invisivel aos NPCs, pausa, batalha junto, saque volta sozinho; jogadores na mesma cidade, fase 2: luta em guerra; conferencia dos feudos; inclui o yama-1)")

-- v89: IDIOMA do mod (pt-BR / ingles). O coop_launcher grava o idioma do jogo (Documentos\Mount&Blade Warband\
-- language.txt) e o auxiliar copia para lua\coop_idioma.txt ("idioma=pt" ou "idioma=en"); relido a cada 3 s.
-- TR(pt, en, tr) devolve o texto no idioma atual. Funcao GLOBAL (o arquivo esta no limite de 200 locais).
-- v114: turco ("idioma=tr"); sem o texto turco, usa o ingles. Os acentos ficam como \ddd (o arquivo e ASCII).
IDIOMA, IDIOMA_T = nil, -1e9
function TR(pt, en, tr)
  local agora = (getTime and getTime()) or 0
  if not IDIOMA or agora - IDIOMA_T > 3000 then
    IDIOMA_T = agora
    local f = io.open("coop_idioma.txt", "rb")
    if f then
      local t = (f:read("*a") or ""):lower():gsub("idioma", "")
      f:close()
      if t:find("tr") then IDIOMA = "tr" elseif t:find("en") then IDIOMA = "en" elseif t:find("pt") then IDIOMA = "pt" end
    end
    IDIOMA = IDIOMA or "pt"
  end
  if IDIOMA == "tr" then
    if tr ~= nil then return tr end
    return en
  end
  if IDIOMA == "en" then return en end
  return pt
end

-- v89c: o module system pergunta o idioma DO MOD (independente do idioma do jogo): reg63 = 1 ingles, 0 portugues,
-- v114: 2 turco
function coop_en()
  game.reg63 = TR(0, 1, 2)
end

-- v65: SERVIDOR da batalha entre jogadores. O PC1, ao preparar a batalha, escreve coop_pvp_dados.txt (lado 0 = PC1,
-- lado 1 = PC2): equipamento de cada personagem (9 espacos) e tropas (id.quantidade). A missao coop_pvp chama:
--   coop_pvp_equip(jogador, lado)          -> poe o equipamento de verdade (reg0 = 1 se pos)
--   coop_pvp_tropas(jogador, lado, agente) -> cria as tropas do lado atras do jogador, no comando dele
local PVP = { MAX = 150 }
function PVP.dados()
  if PVP.d then return PVP.d end
  local d = { [0] = {}, [1] = {}, [2] = {} }           -- v83: lado 2 = grupo NPC (batalha conjunta)
  PVP.dir = ""                                         -- v71: pasta onde esta o arquivo (o resultado vai para la)
  local f
  -- v90: o auxiliar diz em coop_pvp_lua.txt (pasta do jogo) qual e a pasta lua do modulo em uso: pode ser a da
  -- Oficina ("Warband Coop (Steam Workshop)"), e nao Modules\warband_coop
  local fl = io.open("coop_pvp_lua.txt", "rb")
  if fl then
    local dir = ((fl:read("*a") or ""):match("^[^\r\n]+")) or ""
    fl:close()
    if dir ~= "" then
      f = io.open(dir .. "coop_pvp_dados.txt", "rb")
      if f then PVP.dir = dir end
    end
  end
  if not f then f = io.open("coop_pvp_dados.txt", "rb") end
  if not f then
    f = io.open("Modules/warband_coop/lua/coop_pvp_dados.txt", "rb")
    if f then PVP.dir = "Modules/warband_coop/lua/" end
  end
  log("batalha (servidor): dados dos lados " .. (f and "lidos" or "NAO encontrados (uso o personagem de teste)"))
  if f then
    local t = f:read("*a") or ""
    f:close()
    for k, v in t:gmatch("([%w_]+)=([^\r\n]*)") do
      local lado, campo = k:match("^l(%d)(%a+)$")
      if lado and d[tonumber(lado)] then d[tonumber(lado)][campo] = v else d[k] = v end
    end
  end
  PVP.d = d
  return d
end

function coop_pvp_equip(jogador, lado)
  game.reg0 = 0
  local d = PVP.dados()[tonumber(lado) or -1]
  if not d or not d.eq or d.eq == "" then return end
  local slot, n = 0, 0
  local ultimo = (PVP.dados().duelo == "1") and 7 or 8     -- v74: duelo sempre a pe (sem o espaco 8, o cavalo)
  if PVP.eh_cerco() then ultimo = 7 end                    -- v87: em qualquer etapa do cerco, ninguem a cavalo
  for it in (d.eq .. ","):gmatch("(%-?%d+),") do
    it = tonumber(it)
    if it and it >= 0 and slot <= ultimo then
      if pcall(game.player_add_spawn_item, jogador, slot, it) then n = n + 1 end
    end
    slot = slot + 1
  end
  if n > 0 then game.reg0 = 1 end
  log("batalha (servidor): lado " .. tostring(lado) .. " (" .. tostring(d.nome) .. "): " .. n .. " item(ns) do personagem")
end

-- v70: bandeira do mundo do lado (0 = primeira bandeira; -1 = sem): o servidor manda para os jogos, que poem a bandeira
-- nativa sobre a cabeca dos soldados
function coop_pvp_bandeira(lado)
  game.reg0 = -1
  -- v83: o parametro e o TIME: a bandeira e a do primeiro jogador do time (o NPC sozinho fica com a padrao)
  local t, dono = tonumber(lado) or -1, nil
  for _, l in ipairs(PVP.lados_do_time(t)) do if l < 2 and not dono then dono = l end end
  local d = dono and PVP.dados()[dono]
  local b = d and tonumber(d.ban)
  if b and b >= 0 and b < 1000 then game.reg0 = math.floor(b) end
end

-- v68: as tropas nascem como os bots do multiplayer nativo (add_visitors_to_current_scene com TIME e JOGADOR):
-- assim o time chega certo nos jogos dos dois (antes: spawn_agent + agent_set_team so mudava o time no servidor,
-- e nos jogos todo mundo aparecia como aliado - nome verde, "matou um companheiro", golpes estranhos).
-- Elas entram numa fila e nascem 2 por quadro (coop_pvp_fila_tick); ao nascer, vao para a formacao atras do jogador.
PVP.fila, PVP.cont = {}, { [0] = 0, [1] = 0 }

-- v74 (servidor): reg0 = 1 se for um DUELO (so os dois jogadores, a pe, na cena de treino; pontos 0 e 1)
-- v83: reg1 = 1 se for uma batalha CONJUNTA (um jogador lutava contra um grupo NPC e o outro entrou de um lado)
function coop_pvp_modo()
  game.reg0 = (PVP.dados().duelo == "1") and 1 or 0
  game.reg1 = PVP.conj() and 1 or 0
  game.reg2 = (PVP.modo() == "cerco") and 1 or 0       -- v85: liga os gatilhos das muralhas do jogo base (torre, ordens)
  game.reg3 = PVP.eh_cerco() and 1 or 0                -- v87: etapa de cerco: os pontos de entrada tiram o cavalo
  if PVP.conj() then log("batalha (servidor): modo " .. PVP.modo() .. ", cena " .. tostring(PVP.dados().cena)) end
  if game.reg0 == 1 then log("batalha (servidor): e um DUELO (" .. tostring(PVP.dados().cena) .. ")") end
  if game.reg1 == 1 then
    local d = PVP.dados()
    log("batalha (servidor): CONJUNTA contra " .. tostring((d[2] or {}).nome) .. " | times: lado 0 -> " ..
        PVP.time_de(0) .. ", lado 1 -> " .. PVP.time_de(1) .. ", NPC -> " .. PVP.time_de(2) .. " | comecou: lado " .. tostring(d.ini))
  end
end

-- ---------------------------------------------------------------------------------
-- v83: BATALHA CONJUNTA. LADOS: 0 = PC1, 1 = PC2, 2 = o grupo NPC (sem jogador). Cada lado tem um TIME (lNtime):
--   o jogador que estava na batalha (ini) e o time 0, o NPC e o time 1, e quem entrou vai para o time do lado que
--   escolheu. Na batalha entre jogadores (e no duelo) lado = time. Cotas, reserva e reforcos sao por TIME; cada
--   soldado lembra o LADO dono dele (para as baixas) e o jogador que o comanda (cmd; NPC sozinho = sem jogador).
-- ---------------------------------------------------------------------------------
function PVP.conj() return PVP.dados().conj == "1" end

function PVP.time_de(lado)
  if not PVP.conj() then return lado end
  return tonumber((PVP.dados()[lado] or {}).time or "") or lado
end

-- v129: time de quem ATACA as muralhas: quem comecou a batalha, a nao ser que ele estivesse defendendo (def=1)
function PVP.time_atk()
  local t = PVP.time_de(tonumber(PVP.dados().ini or "") or 0)
  if PVP.dados().def == "1" then return 1 - t end
  return t
end

-- (servidor) reg0 = time do jogador que entrou como "lado"
function coop_pvp_time(lado)
  game.reg0 = PVP.time_de(tonumber(lado) or 0)
end

-- lados de um time, na ordem em que as tropas entram: quem comecou a batalha, o outro jogador, o NPC
function PVP.lados_do_time(t)
  local L = {}
  local ini = tonumber(PVP.dados().ini or "") or 0
  local ordem = PVP.conj() and { ini, 1 - ini, 2 } or { 0, 1 }
  for _, l in ipairs(ordem) do if PVP.time_de(l) == t then L[#L + 1] = l end end
  return L
end

function PVP.jogadores_no_time(t)
  local n = 0
  for _, l in ipairs(PVP.lados_do_time(t)) do if l < 2 then n = n + 1 end end
  return n
end

-- v79: TAMANHO DA BATALHA entre jogadores, como no jogo base, mas NUNCA menos de 150 (regra do usuario):
--   tamanho = max(150, tamanho de batalha das opcoes do PC1). Cada lado tem uma COTA de soldados em campo ao mesmo
--   tempo, proporcional ao tamanho do exercito dele (o jogador conta); o que nao cabe fica na RESERVA e entra em
--   ondas de reforco (a cada 10 s, quando o lado esta com menos de 60% da cota), na borda do lado dele.
--   Um lado so perde quando nao tem ninguem vivo E a reserva acabou.
PVP.reserva, PVP.cota, PVP.jog, PVP.ondaT = { [0] = {}, [1] = {} }, nil, {}, { [0] = -1e9, [1] = -1e9 }
PVP.timeIni, PVP.nascendo, PVP.agLado = {}, {}, {}      -- v83: time ja comecou; lado de quem esta nascendo; lado de cada agente

function PVP.lista_tropas(lado)
  local d = PVP.dados()[lado] or {}
  local L, H = {}, {}
  for str, ssz in tostring(d.tp or ""):gmatch("(%d+)%.(%d+)") do
    local tr, n = tonumber(str), tonumber(ssz)
    local okH, heroi = pcall(game.troop_is_hero, tr)
    if not (okH and heroi == true) then
      for _ = 1, n do L[#L + 1] = tr end
    elseif lado == 2 then
      H[#H + 1] = tr                                  -- v85: lordes do grupo NPC entram (primeiro, como no jogo base)
    end                                                -- herois dos jogadores (o jogador, companheiros) nao entram
  end
  for i = #H, 1, -1 do table.insert(L, 1, H[i]) end
  return L
end

-- v85: MODO da batalha conjunta: "campo" (cena multiplayer pelo terreno), "cerco" (cena das muralhas: quem atacou
-- nasce no ponto 0, os defensores nos pontos 10/11/15, como no jogo base) ou "vila" (cena da vila: quem comecou no
-- ponto 1, o outro lado no 3). No cerco o atacante e o time 1 e o defensor o time 0 (os scripts de cerco do jogo
-- base contam com isso).
-- v86: cada etapa do cerco tem o seu modo, com os pontos da missao do jogo base:
--   cerco = muralhas (castle_attack_walls_ladder/_belfry): atacantes 0, defensores 10/11/15
--   saida = defensores saem para lutar fora (castle_attack_walls_defenders_sally): atacantes 0, defensores 3
--   sala  = sala do lorde (besiege_inner_battle_castle): atacantes 0/6/7, defensores 16..20
--   praca = centro da cidade (besiege_inner_battle_town_center): atacantes 0, defensores 2/23..28
--   vila  = quem comecou no 1, o outro lado no 3
PVP.PONTOS = {
  cerco = { atk = { 0 }, def = { 10, 11, 15 } },
  saida = { atk = { 0 }, def = { 3 } },
  sala  = { atk = { 0, 6, 7 }, def = { 16, 17, 18, 19, 20 } },
  praca = { atk = { 0 }, def = { 2, 23, 24, 25, 26, 27, 28 } },
  vila  = { atk = { 1 }, def = { 3 } },
  -- v135: tarefas em dupla (so se a posicao de quem ja estava na luta nao vier: CO.tarefa_pontos)
  covil     = { atk = { 0 }, def = { 2, 3, 4, 5, 6, 7, 8, 9, 10 } },
  emboscada = { atk = { 0 }, def = { 40, 41, 42, 43 } },
  fuga      = { atk = { 24 }, def = { 40, 41, 42, 43 } },
}
function PVP.modo()
  local m = PVP.dados().modo
  if PVP.conj() and PVP.PONTOS[m] then return m end
  return "campo"
end

-- v87: etapas do CERCO (muralhas, saida dos defensores, sala do lorde, praca): todos a pe, tamanho 120 e reforcos
-- como no jogo base. ONDAS = as do jogo base (common_siege_*_reinforcement_check): so no assalto as muralhas;
-- atacante ate 5 ondas (quando tem menos de 6/30 da cota em campo, entram 8/30), defensor ate 7 ondas (menos de
-- 8/30 -> entram 7/30; checa a cada 3 s). Primeira onda so depois de 10 s, e 5 s entre uma onda e outra.
-- Saida, sala e praca nao tem reforcos no jogo base: so quem entrou no comeco luta.
PVP.CERCO = { cerco = true, saida = true, sala = true, praca = true, covil = true, emboscada = true, fuga = true }
PVP.TAM_CERCO = 120
PVP.ONDAS = {
  cerco = { atk = { max = 5, lim = 6, tam = 8, cada = 1 }, def = { max = 7, lim = 8, tam = 7, cada = 3 } },
  covil = { atk = { max = 0, lim = 0, tam = 0, cada = 1 }, def = { max = 9, lim = 12, tam = 15, cada = 3 } },   -- v135
}
PVP.onda = { [0] = 0, [1] = 0 }
PVP.ondaChk = { [0] = 0, [1] = 0 }
function PVP.eh_cerco() return PVP.CERCO[PVP.modo()] == true end

-- regra de ondas do time t no cerco (nil = sem reforcos nessa etapa)
function PVP.regra_onda(t)
  local O = PVP.ONDAS[PVP.modo()]
  if not O then return nil end
  local tIni = PVP.time_atk()
  return (t == tIni) and O.atk or O.def
end

-- no cerco, a reserva so conta enquanto ainda ha ondas para o time (depois, quem sobrou nao entra mais)
function PVP.ondas_acabaram(t)
  if not PVP.eh_cerco() then return false end
  local R = PVP.regra_onda(t)
  return (R == nil) or PVP.onda[t] >= R.max
end

PVP.giro = {}
function PVP.entrada_tropa(t)
  local m = PVP.modo()
  local P = PVP.PONTOS[m]
  if not P then return t * 32 end
  local tIni = PVP.time_atk()
  local L = (t == tIni) and P.atk or P.def                -- quem comecou e o atacante
  local k = m .. t
  PVP.giro[k] = ((PVP.giro[k] or 0) % #L) + 1
  return L[PVP.giro[k]]
end

-- (servidor) reg0 = ponto onde o jogador (time, lado) nasce
function coop_pvp_entrada(time, lado)
  time, lado = tonumber(time) or 0, tonumber(lado) or 0
  if PVP.dados().duelo == "1" then game.reg0 = time; return end
  local m = PVP.modo()
  local P = PVP.PONTOS[m]
  if not P then
    game.reg0 = time * 32 + (PVP.conj() and lado or 0)
  else
    local tIni = PVP.time_atk()
    game.reg0 = ((time == tIni) and P.atk or P.def)[1]
  end
end

-- v86 (servidor): reg0 = 1 quando as tropas iniciais dos dois times ja entraram (os gatilhos de cerco do jogo base
-- dao ordens aos times; antes disso o time 1 ainda nao existia e dava "Invalid Group ID")
function coop_pvp_prontas()
  game.reg0 = (PVP.timeIni[0] and PVP.timeIni[1] and #PVP.fila == 0) and 1 or 0
end

-- v85 (servidor, a cada 1 s): quais jogadores (por LADO) estao no servidor. Na conjunta com os dois no mesmo time, quem
-- sai no meio recua: os soldados dele saem do campo (nao sao baixas), a reserva dele nao entra mais, e no mundo ele
-- leva a punicao da fuga de quem caiu (33%). A batalha segue com o outro; se os dois sairem, o NPC vence.
PVP.viuJ, PVP.saiuJ = {}, {}
function coop_pvp_presenca(a0, a1)
  if not PVP.conj() or PVP.time_de(0) ~= PVP.time_de(1) or PVP.feito then return end
  local A = { [0] = tonumber(a0) == 1, [1] = tonumber(a1) == 1 }
  for l = 0, 1 do
    if A[l] then
      PVP.viuJ[l] = true
    elseif PVP.viuJ[l] and not PVP.saiuJ[l] and A[1 - l] then
      PVP.saiuJ[l] = true
      PVP.retirar(l)
    end
  end
end

function PVP.retirar(l)
  local n = 0
  for ag, dono in pairs(PVP.agLado) do
    if dono == l then
      local okV, vivo = pcall(game.agent_is_alive, ag)
      if okV and vivo == true and pcall(game.agent_fade_out, ag) then n = n + 1 end
    end
  end
  for t = 0, 1 do
    local R = PVP.reserva[t] or {}
    for i = #R, 1, -1 do if R[i].lado == l then table.remove(R, i) end end
  end
  for i = #PVP.fila, 1, -1 do if PVP.fila[i].lado == l then table.remove(PVP.fila, i) end end
  log("batalha (servidor): o jogador do lado " .. l .. " saiu do servidor: " .. n .. " soldado(s) dele recuaram")
end

function PVP.cotas()
  if PVP.cota then return PVP.cota end
  local tam = math.max(30, math.min(150, tonumber(PVP.dados().tam) or 150))   -- v81: escolhido por quem foi atacado
  if PVP.eh_cerco() then tam = PVP.TAM_CERCO end                              -- v87: cerco = 120 (por enquanto)
  -- v83: por TIME (soma os lados do time; cada jogador conta 1)
  local nt = { [0] = 0, [1] = 0 }
  for t = 0, 1 do
    for _, l in ipairs(PVP.lados_do_time(t)) do nt[t] = nt[t] + #PVP.lista_tropas(l) + ((l < 2) and 1 or 0) end
  end
  local n0, n1 = math.max(1, nt[0]), math.max(1, nt[1])
  local c0 = math.floor(tam * n0 / (n0 + n1) + 0.5)
  c0 = math.max(1, math.min(n0, c0))
  local c1 = math.max(1, math.min(n1, tam - c0))
  c0 = math.max(1, math.min(n0, tam - c1))                              -- o que sobrou do lado menor vai para o outro
  PVP.cota, PVP.tam = { [0] = c0, [1] = c1 }, tam
  log(string.format("batalha (servidor): tamanho %d | lado 0: %d em campo de %d | lado 1: %d em campo de %d",
      tam, c0, n0, c1, n1))
  return PVP.cota
end

function PVP.na_fila(t)
  local n = 0
  for _, x in ipairs(PVP.fila) do if x.time == t then n = n + 1 end end
  return n
end

-- v83: reserva de cada TIME, montada uma vez: soldados na ordem dos lados (quem comecou a batalha primeiro).
-- Soldado do NPC num time com jogador fica no comando desse jogador; NPC sozinho fica sem jogador (IA).
function PVP.montar()
  if PVP.montado then return end
  PVP.montado = true
  for t = 0, 1 do
    local R, L, chefe = {}, PVP.lados_do_time(t), nil
    for _, l in ipairs(L) do if l < 2 and not chefe then chefe = l end end
    for _, l in ipairs(L) do
      local cmd = (l < 2) and l or chefe
      for _, tr in ipairs(PVP.lista_tropas(l)) do R[#R + 1] = { tr = tr, lado = l, cmd = cmd } end
    end
    PVP.reserva[t] = R
  end
end

-- passa n soldados da reserva do time para a fila de nascer
function PVP.reforcar(t, n)
  local R = PVP.reserva[t]
  local feitos = 0
  while feitos < n and #R > 0 do
    local e = table.remove(R, 1)
    PVP.fila[#PVP.fila + 1] = { tr = e.tr, time = t, lado = e.lado, cmd = e.cmd }
    feitos = feitos + 1
  end
  return feitos
end

-- lado = o LADO do jogador (0 = PC1, 1 = PC2; na batalha entre jogadores e tambem o time)
function coop_pvp_tropas(jogador, lado, agente)
  if PVP.dados().duelo == "1" then return end          -- v74: duelo sem tropas
  lado = tonumber(lado)
  if lado ~= 0 and lado ~= 1 then return end
  PVP.montar()
  local cota = PVP.cotas()
  PVP.jog[lado] = tonumber(jogador)
  local agora = getTime and getTime() or os.clock() * 1000
  local t = PVP.time_de(lado)
  if PVP.timeIni[t] then return end                    -- v83: o outro jogador do mesmo time ja abriu a entrada
  PVP.timeIni[t] = true
  local n = PVP.reforcar(t, cota[t] - PVP.jogadores_no_time(t))   -- os jogadores ja estao em campo
  PVP.ondaT[t] = agora
  log("batalha (servidor): time " .. t .. ": " .. n .. " soldado(s) entram agora, " .. #PVP.reserva[t] .. " na reserva")
  -- v83: o time so de NPC (sem jogador) entra junto com o primeiro jogador
  local o = 1 - t
  if PVP.jogadores_no_time(o) == 0 and not PVP.timeIni[o] then
    PVP.timeIni[o] = true
    local m = PVP.reforcar(o, cota[o])
    PVP.ondaT[o] = agora
    log("batalha (servidor): time " .. o .. " (NPC): " .. m .. " soldado(s) entram agora, " .. #PVP.reserva[o] .. " na reserva")
  end
end

-- v79 (servidor, a cada 1 s): vivos de cada lado (humanos em campo) -> ondas de reforco.
-- Devolve reg0/reg1 = reserva de cada lado (fila + reserva), para o fim da batalha so contar quem nao tem mais ninguem.
function coop_pvp_reforco(vivos0, vivos1)
  local vivos = { [0] = tonumber(vivos0) or 0, [1] = tonumber(vivos1) or 0 }
  local agora = getTime and getTime() or os.clock() * 1000
  if PVP.cota and PVP.eh_cerco() then
    -- v87: CERCO: ondas do jogo base (limitadas); acabadas as ondas, a reserva do time nao entra mais
    for t = 0, 1 do
      local R = PVP.regra_onda(t)
      PVP.ondaChk[t] = PVP.ondaChk[t] + 1
      if R and PVP.onda[t] < R.max and #PVP.reserva[t] > 0 and PVP.ondaChk[t] >= R.cada
         and agora - PVP.ondaT[t] >= ((PVP.onda[t] == 0) and 10000 or 5000) then
        PVP.ondaChk[t] = 0
        local cota = PVP.cota[t]
        local emCampo = vivos[t] + PVP.na_fila(t)
        if emCampo * 30 < R.lim * cota then
          PVP.ondaT[t] = agora
          PVP.onda[t] = PVP.onda[t] + 1
          local n = PVP.reforcar(t, math.max(1, math.ceil(R.tam * cota / 30)))
          log("batalha (servidor): cerco: onda " .. PVP.onda[t] .. "/" .. R.max .. " do time " .. t .. ": " .. n ..
              " soldado(s); restam " .. #PVP.reserva[t] .. " na reserva")
        end
      end
    end
  elseif PVP.cota and PVP.dados().duelo ~= "1" then
    for lado = 0, 1 do
      local cota = PVP.cota[lado]
      local emCampo = vivos[lado] + PVP.na_fila(lado)
      if #PVP.reserva[lado] > 0 and emCampo < cota * 0.6 and agora - PVP.ondaT[lado] >= 10000 then
        PVP.ondaT[lado] = agora
        local livre = PVP.tam - (vivos[0] + vivos[1] + #PVP.fila)       -- nunca passa do tamanho da batalha
        local n = PVP.reforcar(lado, math.max(0, math.min(cota - emCampo, livre)))
        if n > 0 then log("batalha (servidor): reforco do lado " .. lado .. ": " .. n .. " soldado(s); restam " ..
                          #PVP.reserva[lado] .. " na reserva") end
      end
    end
  end
  game.reg0 = (PVP.ondas_acabaram(0) and 0 or #PVP.reserva[0]) + PVP.na_fila(0)
  game.reg1 = (PVP.ondas_acabaram(1) and 0 or #PVP.reserva[1]) + PVP.na_fila(1)
end

function PVP.reserva_n(lado)
  return #(PVP.reserva[lado] or {}) + PVP.na_fila(lado)
end

-- chamada a cada quadro no servidor: cria ate 2 soldados da fila
function coop_pvp_fila_tick()
  if #PVP.fila == 0 then return end
  local okS, cena = pcall(game.store_current_scene, 0)
  if not okS then return end
  pcall(game.modify_visitors_at_site, cena)
  for _ = 1, 2 do
    local x = table.remove(PVP.fila, 1)
    if not x then break end
    local jog = (x.cmd and PVP.jog[x.cmd]) or -1          -- v83: NPC sozinho = sem jogador (IA)
    PVP.nascendo[#PVP.nascendo + 1] = x.lado              -- v83: coop_pvp_nasceu anota o lado dono do soldado
    local ok, err = pcall(game.add_visitors_to_current_scene, PVP.entrada_tropa(x.time), x.tr, 1, x.time, jog)
    if not ok then
      table.remove(PVP.nascendo)
      log("batalha (servidor): erro ao criar soldado: " .. tostring(err))
    end
  end
  if #PVP.fila == 0 then log("batalha (servidor): todos os soldados criados") end
end

-- ti_on_agent_spawn no servidor: soldado (nao jogador) vai para a formacao atras do jogador que o comanda
function coop_pvp_nasceu(agente)
  local okP, ehJog = pcall(game.agent_is_non_player, agente)
  if not (okP and ehJog == true) then return end
  local okH, humano = pcall(game.agent_is_human, agente)
  if not (okH and humano == true) then return end
  if #PVP.nascendo > 0 then PVP.agLado[tonumber(agente)] = table.remove(PVP.nascendo, 1) end   -- v83
  if PVP.eh_cerco() then
    -- v87: reserva de seguranca (os pontos de entrada ja tiram o cavalo): se ainda nasceu montado, desce e o cavalo some
    local okC, cav = pcall(game.agent_get_horse, 0, agente)
    cav = okC and tonumber(cav)
    if cav and cav >= 0 then
      pcall(game.agent_set_horse, agente, -1)
      pcall(game.agent_fade_out, cav)
      PVP.desmontados = (PVP.desmontados or 0) + 1
      if PVP.desmontados == 1 then log("batalha (servidor): cerco: soldado nasceu a cavalo; desmontado") end
    end
  end
  local okT, lado = pcall(game.agent_get_team, 0, agente)
  lado = okT and tonumber(lado)
  if lado ~= 0 and lado ~= 1 then return end
  local okG, jog = pcall(game.agent_get_group, 0, agente)
  if not okG or not tonumber(jog) or tonumber(jog) < 0 then return end
  local okA, lider = pcall(game.player_get_agent_id, 0, jog)
  if not okA or not tonumber(lider) or tonumber(lider) < 0 then return end
  pcall(game.set_fixed_point_multiplier, 100)
  if not pcall(game.agent_get_position, 1, lider) then return end
  local i = PVP.cont[lado]
  PVP.cont[lado] = i + 1
  local fila, col = math.floor(i / 15), i % 15
  pcall(game.copy_position, 2, 1)
  pcall(game.position_move_y, 2, -400 - fila * 180)          -- atras do jogador, em filas de 15
  pcall(game.position_move_x, 2, (col - 7) * 160)
  pcall(game.agent_set_position, agente, 2)
end

-- ---------------------------------------------------------------------------------
-- v71: RESULTADO DA BATALHA ENTRE JOGADORES (no servidor)
-- Cada soldado que cai e anotado por lado e tipo: ferido (nocauteado, ou sobreviveu ao golpe: 25% + 4% por ponto de
-- Cirurgia do lado) ou morto. No fim o servidor grava coop_pvp_resultado.txt (ao lado do coop_pvp_dados.txt):
--   id, mundo, vencedor (-1 = ninguem), motivo (exercito | saiu | empate | tempo | fuga), fugiu (lado), fuga_pct,
--   fuga_moral, preso (1 = o perdedor foi capturado, 33%), lNnome, lNmortos, lNferidos (tropa.qtd,...), lNko.
-- O PC1 le o arquivo ao voltar ao mundo, aplica o lado 0 e manda tudo ao PC2, que aplica o lado 1.
-- ---------------------------------------------------------------------------------
PVP.baixas = { [0] = { m = {}, f = {} }, [1] = { m = {}, f = {} }, [2] = { m = {}, f = {} } }
PVP.ko = { [0] = 0, [1] = 0, [2] = 0 }
PVP.feito = false

local function pvp_lista(t)
  local L = {}
  for tr, n in pairs(t) do if n > 0 then L[#L + 1] = tr .. "." .. n end end
  return table.concat(L, ",")
end

local function pvp_semente()
  if PVP.semeado then return end
  PVP.semeado = true
  local okT, t = pcall(os.time)
  math.randomseed((okT and t or 0) + math.floor((getTime and getTime() or 0) % 100000))
  math.random(); math.random()
end

-- ti_on_agent_killed_or_wounded no servidor
function coop_pvp_caiu(agente, ferido)
  local okH, humano = pcall(game.agent_is_human, agente)
  if not (okH and humano == true) then return end
  local okT, lado = pcall(game.agent_get_team, 0, agente)
  lado = okT and tonumber(lado)
  if lado ~= 0 and lado ~= 1 then return end
  local okP, naoJog = pcall(game.agent_is_non_player, agente)
  if not (okP and naoJog == true) then
    -- v83: o LADO do jogador (slot 152), que na batalha conjunta pode ser diferente do time
    local okJ, pj = pcall(game.agent_get_player_id, 0, agente)
    local okS, lj = pcall(game.player_get_slot, 0, okJ and pj or -1, 152)
    lj = okS and tonumber(lj)
    PVP.ko[(lj == 0 or lj == 1) and lj or lado] = 1      -- o jogador caiu (fica assistindo)
    return
  end
  lado = PVP.agLado[tonumber(agente)] or lado           -- v83: lado dono do soldado (0, 1 ou 2 = NPC)
  local okR, tr = pcall(game.agent_get_troop_id, 0, agente)
  tr = okR and tonumber(tr)
  if not tr then return end
  pvp_semente()
  local B = PVP.baixas[lado]
  local d = PVP.dados()[lado] or {}
  local chance = math.min(85, 25 + 4 * (tonumber(d.cir) or 0))
  if tonumber(ferido) == 1 or math.random(1, 100) <= chance then
    B.f[tr] = (B.f[tr] or 0) + 1
  else
    B.m[tr] = (B.m[tr] or 0) + 1
  end
end

local function pvp_gravar(vencedor, motivo, extra)
  if PVP.feito then return end
  PVP.feito = true
  pvp_semente()
  local d = PVP.dados()
  local okT, t = pcall(os.time)
  local L = {
    "id=" .. tostring(okT and t or 0) .. tostring(math.random(1000, 9999)),
    "mundo=" .. tostring(d.mundo or 0),
    "vencedor=" .. tostring(vencedor),
    "motivo=" .. motivo,
  }
  for k, v in pairs(extra or {}) do L[#L + 1] = k .. "=" .. tostring(v) end
  -- derrota (o exercito inteiro caiu ou o jogador saiu): 33% de chance de o perdedor virar prisioneiro
  local preso = 0
  local duelo = (d.duelo == "1")
  local conj = PVP.conj()
  local aliados = conj and PVP.time_de(0) == PVP.time_de(1)
  if aliados then
    -- v83: os dois jogadores juntos contra o NPC: se o NPC venceu, os dois ficam presos com ele (1 dia, como no PvP);
    -- se os jogadores venceram, ninguem e preso
    if vencedor == PVP.time_de(2) and (motivo == "exercito" or motivo == "saiu") then preso = 1 end
  elseif not duelo and vencedor >= 0 and (motivo == "exercito" or motivo == "saiu") and math.random(1, 100) <= 33 then
    preso = 1
  end
  L[#L + 1] = "preso=" .. preso
  L[#L + 1] = "duelo=" .. (duelo and 1 or 0)          -- v74: duelo: sem punicao (+64 XP aos dois, perdedor 15% de vida)
  if conj then
    -- v83: vencedor e fugiu sao TIMES; cada lado diz o time dele. npc = id do grupo NPC no mundo
    L[#L + 1] = "conj=1"
    L[#L + 1] = "npc=" .. tostring(d.npc or -1)
    L[#L + 1] = "ini=" .. tostring(d.ini or 0)
    for lado = 0, 2 do L[#L + 1] = "l" .. lado .. "time=" .. PVP.time_de(lado) end
    for lado = 0, 1 do if PVP.saiuJ[lado] then L[#L + 1] = "l" .. lado .. "saiu=1" end end   -- v85
    L[#L + 1] = "tipo=" .. tostring(d.tipo or "grupo")
    L[#L + 1] = "modo=" .. PVP.modo()
  end
  for lado = 0, (conj and 2 or 1) do
    L[#L + 1] = "l" .. lado .. "nome=" .. tostring((d[lado] or {}).nome or "")
    L[#L + 1] = "l" .. lado .. "mortos=" .. pvp_lista(PVP.baixas[lado].m)
    L[#L + 1] = "l" .. lado .. "feridos=" .. pvp_lista(PVP.baixas[lado].f)
    L[#L + 1] = "l" .. lado .. "ko=" .. PVP.ko[lado]
  end
  local txt = table.concat(L, "\r\n") .. "\r\n"
  local f = io.open((PVP.dir or "") .. "coop_pvp_resultado.txt", "wb")
  if f then f:write(txt); f:close() end
  log("batalha (servidor): resultado gravado (" .. motivo .. ", vencedor " .. tostring(vencedor) .. ", preso " .. preso ..
      ")" .. (f and "" or " FALHOU: nao consegui gravar o arquivo"))
end

-- fim decidido pelo servidor. motivo: 1 = exercito inteiro caiu, 2 = jogador saiu, 3 = os dois cairam, 4 = tempo
function coop_pvp_fim_servidor(vencedor, motivo)
  local nomes = { [1] = "exercito", [2] = "saiu", [3] = "empate", [4] = "tempo" }
  vencedor = tonumber(vencedor) or -1
  -- v87: no cerco, o ATACANTE que acabou as ondas com gente ainda na reserva nao foi destruido: recua, como no jogo
  -- base (perde so quem caiu; sem prisao). O defensor que acaba as ondas perde a etapa.
  local perdeu = 1 - vencedor
  if tonumber(motivo) == 1 and vencedor >= 0 and PVP.eh_cerco() and #(PVP.reserva[perdeu] or {}) > 0
     and perdeu == PVP.time_atk() then
    log("batalha (servidor): cerco: o time " .. perdeu .. " (atacante) ficou sem ondas e recuou; " ..
        #PVP.reserva[perdeu] .. " nao chegaram a lutar")
    pvp_gravar(vencedor, "fuga", { fugiu = perdeu, fuga_pct = 0, fuga_moral = 0 })
    return
  end
  pvp_gravar(vencedor, nomes[tonumber(motivo)] or "tempo")
end

-- Tab -> fugir (no servidor). reg0 = 1: pode (o resultado ja foi gravado); 0: desvantagem demais.
-- Pode com mais tropas (sem punicao), com ate 20% a menos (perde 10% das tropas e 10 de moral) ou nocauteado
-- (sempre; perde 33%). Com 20% ou mais a menos, nao pode.
function coop_pvp_fuga(time, meus, deles, ko)
  time, meus, deles, ko = tonumber(time), tonumber(meus) or 0, tonumber(deles) or 0, tonumber(ko) or 0
  game.reg0 = 0
  if time ~= 0 and time ~= 1 then return end
  -- v79: conta tambem a reserva de reforcos de cada lado (o exercito inteiro, nao so quem esta em campo)
  meus, deles = meus + PVP.reserva_n(time), deles + PVP.reserva_n(1 - time)
  local pct, moral
  if PVP.dados().duelo == "1" then
    -- v74: no duelo o Tab e desistir: perde o duelo, sem outra punicao
    PVP.ko[time] = 1
    pvp_gravar(1 - time, "fuga", { fugiu = time, fuga_pct = 0, fuga_moral = 0 })
    log("batalha (servidor): lado " .. time .. " desistiu do duelo")
    game.reg0 = 1
    return
  end
  if ko == 1 then pct, moral = 33, 0
  elseif meus > deles then pct, moral = 0, 0
  elseif meus * 5 > deles * 4 then pct, moral = 10, 10
  else
    log("batalha (servidor): lado " .. time .. " quis fugir com " .. meus .. " contra " .. deles .. ": desvantagem demais")
    return
  end
  if ko == 1 and not PVP.conj() then PVP.ko[time] = 1 end   -- v83: na conjunta "time" nao e o lado
  -- v83: na conjunta o time inteiro recua (os dois jogadores, se estiverem juntos); fugiu = o TIME
  pvp_gravar(1 - time, "fuga", { fugiu = time, fuga_pct = pct, fuga_moral = moral })
  log("batalha (servidor): lado " .. time .. " fugiu (" .. meus .. " contra " .. deles .. ", perde " .. pct .. "%)")
  game.reg0 = 1
end

-- v60: no SERVIDOR DEDICADO da batalha entre jogadores (mesmo modulo, mesma pasta lua) o coop do mapa nao roda
do
  local okD, ded = pcall(game.multiplayer_is_dedicated_server)
  if okD and ded == true then
    log("servidor dedicado (batalha entre jogadores): o coop do mapa nao roda aqui")
    return
  end
end

local function ler(nome)
  local f = io.open(nome, "rb")
  if not f then return nil end
  local t = f:read("*a")
  f:close()
  return t
end

local function escrever(nome, txt)
  local f = io.open(nome, "wb")
  if f then
    f:write(txt)
    f:close()
  end
end

-- v95: COPIA DE BATALHA. Esta janela foi aberta pelo auxiliar (COOP_COPIA=1) so para a batalha entre jogadores; o
-- jogo do mundo continua aberto, parado. Aqui nada do coop roda (os arquivos coop_* sao do jogo do mundo): o menu
-- principal nao faz nada e a missao so avisa, em coop_copia.txt, quando entrou ("batalha") e quando acabou ("fim").
do
  -- o auxiliar grava coop_copia_abrir.txt logo antes de abrir a copia; ela consome a marca aqui (o jogo do mundo ja
  -- esta aberto, entao so a copia carrega o main.lua nesse meio tempo). COOP_COPIA=1 vale tambem, se chegar.
  local marca = ler("coop_copia_abrir.txt")
  local okE, v = pcall(function() return os.getenv("COOP_COPIA") end)
  if (okE and v == "1") or (marca and marca:match("^%d")) then
    escrever("coop_copia_abrir.txt", "")
    log("COPIA DE BATALHA: esta janela so faz a batalha entre jogadores")
    local function zera() for i = 0, 9 do game["reg" .. i] = 0 end end
    for _, nome in ipairs({ "coop_menu_principal", "coop_menu_tick", "coop_tick", "coop_volta_lobby",
        "coop_carregar_visivel", "coop_batalha_ativa", "coop_force_refresh", "coop_prepare_form", "coop_cmd_host",
        "coop_cmd_join", "coop_cmd_stop", "coop_cmd_paste", "coop_cmd_start", "coop_set_ip", "coop_clear_ip" }) do
      _G[nome] = zera
    end
    function coop_pvp_comecou()
      escrever("coop_copia.txt", "batalha\r\n")
      log("COPIA DE BATALHA: entrei na batalha")
    end
    function coop_pvp_saindo()
      escrever("coop_copia.txt", "fim\r\n")
      log("COPIA DE BATALHA: a batalha acabou; o auxiliar fecha esta janela")
    end
    return
  end
end

local function aparar(s)
  s = tostring(s or "")
  s = s:gsub("^%s+", "")
  s = s:gsub("%s+$", "")
  return s
end

-- aviso temporario mostrado no lugar do texto de estado (ex.: "IP invalido")
local aviso, avisoAte = nil, 0
local forcar = true
local function mostrar_aviso(msg)
  aviso = msg
  avisoAte = getTime() + 6000                       -- v119d: 3 s passava despercebido
  forcar = true
end

-- aceita IP (cada numero de 0 a 255), nome de PC, e os dois com ":porta". v135: antes "999.1.1.1" ou "192.168.1" passava
-- e a tela ficava em "Conectando" para sempre
local function endereco_valido(t)
  t = aparar(t)
  if #t == 0 or #t > 60 then return false end
  local ip, porta = t:match("^(.-):(%d+)$")
  if ip then
    porta = tonumber(porta)
    if porta < 1 or porta > 65535 then return false end
    t = ip
  end
  if not t:match("^[%w%.%-]+$") then return false end
  if t:match("^[%d%.]+$") then
    local a, b, c, d = t:match("^(%d+)%.(%d+)%.(%d+)%.(%d+)$")
    if not a then return false end
    a, b, c, d = tonumber(a), tonumber(b), tonumber(c), tonumber(d)
    return a >= 1 and a <= 223 and b <= 255 and c <= 255 and d >= 1 and d <= 254
  end
  return not t:match("^[%.%-]") and not t:match("[%.%-]$") and not t:match("%.%.")
end

local function ler_pares(nome)
  local r = {}
  local t = ler(nome)
  if t then
    for k, v in t:gmatch("([%w_]+)=([^\r\n]*)") do r[k] = v end
  end
  return r
end

-- ---------------------------------------------------------------- configuracao
local cfg = { ip = "127.0.0.1", port = "7777" }
do
  local salvo = ler_pares("coop_config.txt")
  if salvo.ip and salvo.ip ~= "" then cfg.ip = salvo.ip end
  if salvo.port and salvo.port ~= "" then cfg.port = salvo.port end
end

local function salvar_cfg()
  escrever("coop_config.txt", "ip=" .. cfg.ip .. "\r\nport=" .. cfg.port .. "\r\n")
end

local function numero_porta()
  local p = tonumber(cfg.port)
  if not p or p < 1 or p > 65535 then p = 7777 end
  return math.floor(p)
end

-- ---------------------------------------------------------------- comandos ao auxiliar
local function enviar_comando(texto)
  -- o numero na frente faz o auxiliar perceber que e um comando novo, mesmo repetido
  escrever("coop_cmd.txt", tostring(getTime()) .. "|" .. texto .. "\r\n")
  log("comando: " .. texto)
end

function coop_cmd_host()
  enviar_comando("host|" .. numero_porta())
end

function coop_cmd_join()
  cfg.ip = aparar(cfg.ip)
  if cfg.ip == "" then
    log("Conectar: sem IP (caixa vazia)")                                -- v119d: toda recusa vai para o log
    mostrar_aviso(TR("Digite o IP do host (o da rede local ou o da VPN).", "Type the host's IP (the local network or VPN one).",
      "Host'un IP adresini yaz\196\177n (yerel a\196\159 veya VPN adresi)."))
    return
  end
  if not endereco_valido(cfg.ip .. ":" .. tostring(cfg.port)) then
    log("Conectar: IP invalido '" .. cfg.ip:sub(1, 40) .. "'")
    mostrar_aviso(TR("IP invalido (ex.: 192.168.1.7). Voces dois estao na mesma rede local (LAN) ou na mesma VPN?",
      "Invalid IP (e.g. 192.168.1.7). Are you both on the same local network (LAN) or the same VPN?",
      "Ge\195\167ersiz IP (\195\182rn. 192.168.1.7). \196\176kiniz de ayn\196\177 yerel a\196\159da (LAN) veya ayn\196\177 VPN'de misiniz?"))
    return
  end
  salvar_cfg()
  enviar_comando("join|" .. cfg.ip .. "|" .. numero_porta())
end

function coop_cmd_stop()
  enviar_comando("stop")
end

-- texto digitado nas caixas do formulario chega no registrador s0
-- aceita "192.168.1.7" ou "192.168.1.7:7777"
local function definir_endereco(texto)
  texto = aparar(texto):gsub("^%a+://", "")
  local ip, porta = texto:match("^([%w%.%-]+):(%d+)$")
  if ip then
    cfg.ip = ip
    cfg.port = porta
  else
    cfg.ip = texto
  end
end

function coop_set_ip()
  -- v119d: a caixa vazia (evento ao clicar nela/fora dela) nao apaga o IP colado; "Limpar" usa coop_clear_ip
  if aparar(game.s0) == "" and aparar(cfg.ip) ~= "" then return end
  definir_endereco(game.s0)
end

-- devolve o ip lembrado (s11), para preencher o formulario
function coop_prepare_form()
  if cfg.port ~= "7777" then
    game.s11 = cfg.ip .. ":" .. cfg.port
  else
    game.s11 = cfg.ip
  end
  forcar = true
end

-- botao "Colar IP": o auxiliar le a area de transferencia e escreve em coop_clip.txt
local aguardaClip = false
function coop_cmd_paste()
  aguardaClip = true
  enviar_comando("clip")
end

-- host: avisa o outro jogador que a partida vai comecar
function coop_cmd_start()
  escrever("coop_out.txt", "start|" .. tostring(getTime()))
  log("host mandou iniciar a partida")
end

function coop_clear_ip()
  cfg.ip = ""
  forcar = true
end

function coop_force_refresh()
  forcar = true
end

-- ---------------------------------------------------------------- estado da conexao
local function auxiliar_vivo(st)
  local beat = tonumber(st.beat)
  if not beat then return false end
  local ok, agora = pcall(os.time)
  if not ok or not agora then return true end   -- sem como conferir o relogio
  return math.abs(agora - beat) <= 5
end

function coop_aux_vivo(st) return auxiliar_vivo(st) end        -- (global: usado pela tabela CO)

local ultimo = 0
local cache = { peer = 0, texto = " ", mudou = 0, clip = 0, clipIp = "", start = 0, saves = 0, cw = 0 }
local hostNoMapa = false   -- o outro jogador ja esta no mapa da campanha (continua ligado ate a conexao cair)
local ultimoClip = ler("coop_clip.txt")   -- conteudo antigo e ignorado
local diagFeito = false
local ultimoTexto = nil
local conectadoAntes = false
local ultimoIn = ler("coop_in.txt")      -- mensagens antigas sao ignoradas
local ultimoStatus = nil
local estiveNoMundo = false   -- o PC2 (cliente) ja esteve dentro do mundo do host nesta sessao
local mundoAvisado = false    -- o auxiliar ja foi avisado de que o mundo recebido foi carregado

-- Chamada pelo module system a cada quadro enquanto o menu COOP esta aberto.
-- Devolve:  reg0 = outro jogador conectado (0/1)
--           reg2 = o texto de estado mudou desde a ultima entrega (0/1)
--           reg3 = chegou um IP colado (0/1)
--           reg4 = o outro jogador ja esta no mapa (0/1)
--           reg5 = ja existe um mundo salvo na pasta de saves (0/1)
--           reg6 = o mundo do host ja foi recebido neste PC (0/1)
--           s11  = texto de estado para mostrar no formulario
--           s13  = IP colado
-- Diagnostico (uma vez): o jogo carregou os meshes das imagens dos arquivos .brf?
local function diagnostico_meshes()
  if diagFeito then return end
  diagFeito = true
  local ok, n = pcall(game.getNumMeshes)
  if not ok then
    log("diagnostico: getNumMeshes falhou: " .. tostring(n))
    return
  end
  log("diagnostico: meshes carregados dos .brf = " .. tostring(n))
  local achou = { coop_fundo = false, coop_conectar = false, coop_fundo2 = false, coop_conectar2 = false,
                  white_plane = false, pic_bandits = false, load_window = false, mp_ui_host_main = false }
  for i = 0, n do
    local ok2, nome = pcall(game.getMeshId, i)
    if ok2 and achou[nome] ~= nil then achou[nome] = true end
  end
  for nome, presente in pairs(achou) do
    log("diagnostico: mesh '" .. nome .. "' " .. (presente and "PRESENTE" or "AUSENTE"))
  end
end

function coop_tick()
  diagnostico_meshes()
  local agora = getTime()
  if agora - ultimo >= 300 then            -- le o arquivo no maximo ~3 vezes por segundo
    ultimo = agora
    local st = ler_pares("coop_status.txt")
    if st.beat then
      ultimoStatus = st                       -- leitura completa
    elseif ultimoStatus then
      st = ultimoStatus                       -- arquivo lido pela metade: usa a ultima leitura boa
    end
    local vivo = auxiliar_vivo(st)

    -- o menu COOP so aparece no menu principal: se o PC2 estava no mundo, ele saiu (sair sem salvar, etc.)
    if estiveNoMundo then
      estiveNoMundo = false
      hostNoMapa = false
      if vivo then
        log("o PC2 saiu do mundo: pedindo ao auxiliar para desconectar e apagar o mundo recebido")
        enviar_comando("purge")
      end
    end

    local peer = (vivo and st.peer == "1") and 1 or 0
    local texto
    if not vivo then
      texto = TR("O programa auxiliar nao esta aberto. Feche o jogo e abra pelo coop_launcher.", "The helper program is not running. Close the game and open it with coop_launcher.",
      "Yard\196\177mc\196\177 program a\195\167\196\177k de\196\159il. Oyunu coop_launcher ile a\195\167\196\177p tekrar deneyin.")
    elseif st.state == "connected" then
      texto = TR("Conectado!", "Connected!", "Ba\196\159land\196\177!")
    elseif st.state == "connecting" and st.detail and st.detail ~= "" then       -- v135: 3 tentativas sem resposta
      texto = tostring(st.target or "?") .. TR(" nao responde. Confira o IP e se os dois estao na mesma rede (LAN) ou VPN. Tentando...",
        " does not answer. Check the IP and that you both are on the same LAN or VPN. Trying...",
        " yan\196\177t vermiyor. IP'yi ve ikinizin ayn\196\177 LAN veya VPN'de oldu\196\159unu kontrol edin. Deneniyor...")
    elseif st.state == "connecting" then
      texto = TR("Conectando em ", "Connecting to ", "Ba\196\159lan\196\177l\196\177yor: ") .. tostring(st.target or "?") .. " ..."
    elseif st.state == "waiting" then
      texto = TR("Aguardando jogador...", "Waiting for player...", "Oyuncu bekleniyor...")
    elseif st.state == "error" then
      texto = TR("Erro: ", "Error: ", "Hata: ") .. tostring(st.detail or TR("desconhecido", "unknown", "bilinmiyor"))
    elseif st.state == "idle" and st.detail == "host_closed" then
      texto = TR("O host fechou o lobby.", "The host closed the lobby.", "Host lobiyi kapatt\196\177.")
    elseif st.state == "idle" and st.detail == "full" then
      texto = TR("O lobby esta cheio.", "The lobby is full.", "Lobi dolu.")
    elseif st.state == "idle" and st.detail == "diff_version" then
      texto = TR("O host usa outra versao do mod.", "The host uses a different version of the mod.", "Host modun farkl\196\177 bir s\195\188r\195\188m\195\188n\195\188 kullan\196\177yor.")
    elseif st.state == "idle" and st.detail == "p2_left" then
      texto = TR("O jogador 2 saiu: entre de novo.", "Player 2 left: join again.", "2. oyuncu \195\167\196\177kt\196\177: yeniden kat\196\177l\196\177n.")
    elseif st.state == "idle" and st.detail == "lost" then
      texto = TR("A conexao com o host foi perdida.", "The connection to the host was lost.", "Host ile ba\196\159lant\196\177 koptu.")
    else
      texto = " "
    end

    if aviso and agora < avisoAte then
      texto = aviso
    end

    cache.peer = peer
    cache.saves = ((tonumber(st.saves) or 0) > 0) and 1 or 0   -- o auxiliar diz se ja existe mundo salvo
    cache.cw = ((tonumber(st.coopworld) or 0) > 0) and 1 or 0  -- 1 = o mundo do host ja chegou (coop_mundo.sav)
    cache.texto = texto
    if forcar or texto ~= ultimoTexto then
      ultimoTexto = texto
      forcar = false
      cache.mudou = 1
    end

    -- IP colado (resposta do botao "Colar IP")
    local clip = ler("coop_clip.txt")
    if clip and clip ~= ultimoClip then
      ultimoClip = clip
      if aguardaClip then
        aguardaClip = false
        local conteudo = clip:match("^[^|]*|(.*)$") or ""
        conteudo = conteudo:match("^[^\r\n]*") or ""
        if aparar(conteudo) == "" then
          log("area de transferencia vazia ou ilegivel")
          mostrar_aviso(TR("A area de transferencia esta vazia.", "The clipboard is empty.", "Pano bo\197\159."))
        elseif not endereco_valido(conteudo:gsub("^%a+://", "")) then
          log("texto copiado nao parece um IP")
          mostrar_aviso(TR("O texto copiado nao parece um IP.", "The copied text does not look like an IP.", "Kopyalanan metin bir IP adresine benzemiyor."))
        else
          definir_endereco(conteudo)
          cache.clipIp = (cfg.port ~= "7777") and (cfg.ip .. ":" .. cfg.port) or cfg.ip
          cache.clip = 1
          log("IP colado: " .. cache.clipIp .. "; conectando sozinho")
          -- v119d (relato de jogador: "the connect button just doesnt seem to work"; o log dele tinha o IP colado e
          -- nenhum join): colar um IP valido ja conecta, sem depender do botao Conectar
          coop_cmd_join()
        end
      end
    end

    if (peer == 1) ~= conectadoAntes then
      conectadoAntes = (peer == 1)
      if peer ~= 1 then hostNoMapa = false end
      log("outro jogador " .. (conectadoAntes and "CONECTOU" or "DESCONECTOU"))
    end

    if peer == 1 then
      local t = ler("coop_in.txt")
      if t and t ~= ultimoIn then
        ultimoIn = t
        local conteudo = t:match("^%d+|(.*)$") or ""
        if not conteudo:match("^pos|") then
          log("recebido: " .. (t:gsub("[\r\n]+", " ")))   -- posicoes (varias por segundo) nao entram no log
        end
        if conteudo:match("^pos|") or conteudo:match("^start") then
          if not hostNoMapa then log("o outro jogador ja esta no mapa") end
          hostNoMapa = true
        end
      end
    end
  end

  if coop_retorno_tick then pcall(coop_retorno_tick, cache.peer) end   -- v88: PC2 caiu na volta da batalha
  game.reg0 = cache.peer
  game.reg2 = cache.mudou
  game.reg3 = cache.clip
  game.reg4 = hostNoMapa and 1 or 0
  game.reg5 = cache.saves
  game.reg6 = cache.cw
  game.s11 = cache.texto
  game.s13 = cache.clipIp
  cache.mudou = 0
  cache.clip = 0
end


-- ======================================================================
--  MARCO 3b: a party do outro jogador aparece e se mexe no mapa
--  Precisa dos arquivos copiados para lua\msfiles (veja copiar_msfiles.bat):
--  header_operations.py, header_parties.py, ID_parties.py, ID_party_templates.py,
--  ID_troops.py, ID_factions.py
-- ======================================================================
local ghost = nil              -- id da party que representa o outro jogador
local ghostNome = nil          -- nome dado a party fantasma (serve para reconhecer ela)
local ultimoMundo = 0
local ultimaData = nil
local ultimoPos = ""
local ultimoEnvio = 0
local avisosMundo = {}
local alvo = nil               -- ultima posicao recebida do outro jogador {x, y}
local atual = nil              -- posicao em que a party fantasma esta agora (suavizada)
local ultimoFrame = 0
local tropasFantasma = nil     -- quantas tropas a party fantasma tem agora

local function aviso_unico(chave, msg)
  if not avisosMundo[chave] then
    avisosMundo[chave] = true
    log(msg)
  end
end

-- v51: remover um grupo que esta numa batalha deixa a batalha "orfa" gravada no save, e o jogo cai ao carregar
-- (EXCEPTION_ACCESS_VIOLATION em mbGame::addBattleTrack). Antes de remover: tira ele (e o oponente) da batalha.
local SOLTAR_DO_FANTASMA = nil       -- v113: preenchido mais abaixo (CO.soltar_do_fantasma)

local function remover_seguro(id)
  -- v113: nenhum grupo pode continuar com a IA apontando para o grupo removido: quando chega "nele", o jogo cai
  -- (EXCEPTION_ACCESS_VIOLATION em mbGame::startEncounter -> getPartyRelation, 3 vezes nos logs do host de 09/12)
  if SOLTAR_DO_FANTASMA then
    local okS, errS = pcall(SOLTAR_DO_FANTASMA, id)
    if not okS then log("remover grupo: erro ao soltar quem o seguia: " .. tostring(errS)) end
  end
  if COOP_YAMA and COOP_YAMA.soltar_batalha then pcall(COOP_YAMA.soltar_batalha, id) end   -- [yama-1] batalha orfa
  if COOP_YAMA and COOP_YAMA.sair then pcall(COOP_YAMA.sair, id) end    -- v121: so se a batalha for mesmo dele
  pcall(game.party_detach, id)
  return pcall(game.remove_party, id)
end

local function constantes_ok()
  local nomes = { "p_main_party", "pt_looters", "trp_looter", "fac_neutral", "ai_bhvr_hold" }
  local faltam = {}
  for _, n in ipairs(nomes) do
    if game.const[n] == nil then faltam[#faltam + 1] = n end
  end
  if #faltam > 0 then
    aviso_unico("const", "faltam constantes em lua\\msfiles: " .. table.concat(faltam, ", ") ..
                " (rode copiar_msfiles.bat e copie a pasta lua\\msfiles)")
    return false
  end
  return true
end

local function fantasma_vivo()
  if not ghost then return false end
  local pok, naoFalhou = pcall(game.party_is_active, ghost)
  if not (pok and naoFalhou == true) then
    -- v92: party ESCONDIDA de proposito (pf_disabled: carregando, preso, cidade) nao conta como "ativa", mas existe.
    -- Antes ela era dada como morta e recriada a cada mensagem (13 parties criadas em 3 s no teste de 04/12).
    if FANTASMA_OCULTO == ghost then
      local okM, marca = pcall(game.party_get_slot, 0, ghost, 908)
      return okM and marca == 7347
    end
    return false
  end
  -- num mundo recarregado, o mesmo numero pode ser de OUTRA party: confere a marca (v48) ou o nome
  local okM, marca = pcall(game.party_get_slot, 0, ghost, 908)
  if okM and marca == 7347 then return true end
  game.str_store_party_name(5, ghost)
  return game.s5 == ghostNome
end

-- Parties do outro jogador ficam gravadas no save. Ao carregar o mundo, as antigas continuam la (paradas).
-- Esta funcao acha e remove qualquer party com o nome de "fantasma", menos a atual.
local NOMES_FANTASMA = { ["Jogador 2"] = true, ["Jogador 1 (Host)"] = true, ["Player 2"] = true, ["Player 1 (Host)"] = true,
                         ["Oyuncu 2"] = true, ["Oyuncu 1 (Host)"] = true }

local function limpar_orfas()
  local removidas = 0
  for id = 1, 3000 do
    if id ~= ghost and not (COOP_XJ and COOP_XJ.eh(id)) then      -- (imagens vivas dos jogadores 3-4 ficam)
      local pok, naoFalhou = pcall(game.party_is_active, id)
      if pok and naoFalhou == true then
        game.str_store_party_name(5, id)
        local okM, marca = pcall(game.party_get_slot, 0, id, 908)          -- v48: marca da party do outro jogador
        local okB, marcaB = pcall(game.party_get_slot, 0, id, 909)         -- v55: marca dos "Bandidos" de imagem
        if NOMES_FANTASMA[game.s5] or (okM and marca == 7347) or (okB and marcaB == 7348) then
          remover_seguro(id)
          removidas = removidas + 1
        end
      end
    end
  end
  if removidas > 0 then
    log("removi " .. removidas .. " party(s) fantasma antiga(s) gravada(s) no save")
  end
end

local function remover_fantasma()
  if ghost and fantasma_vivo() then
    remover_seguro(ghost)
    log("party do outro jogador removida")
  end
  ghost = nil
  alvo, atual = nil, nil
  limpar_orfas()
end

local function ajustar_tropas(id, n)
  n = math.max(1, math.floor(n or 1))
  if tropasFantasma == n then return end
  local c = game.const
  game.party_clear(id)
  game.party_add_members(id, c.trp_looter, n)
  tropasFantasma = n
end

-- icone de jogador no mapa (usa o primeiro que existir em ID_map_icons.py)
local function icone_fantasma(id)
  local tentados = {}
  for _, nome in ipairs({ "icon_player_horseman", "icon_player", "icon_gray_knight", "icon_knight" }) do
    local v = game.const[nome]
    if v ~= nil then
      local ok, err = pcall(game.party_set_icon, id, v)
      log("icone '" .. nome .. "' (valor " .. tostring(v) .. ") aplicado: " .. tostring(ok) ..
          ((ok and "") or (" erro: " .. tostring(err))))
      if ok then return end
    else
      tentados[#tentados + 1] = nome
    end
  end
  log("icones nao encontrados em lua\\msfiles: " .. table.concat(tentados, ", ") ..
      " (rode copiar_msfiles.bat e copie lua\\msfiles)")
end

local function criar_fantasma(nome, n)
  if not constantes_ok() then return nil end
  ghost = nil
  limpar_orfas()                     -- nada de duas parties do mesmo jogador
  local c = game.const
  game.spawn_around_party(c.p_main_party, c.pt_looters)
  local id = game.reg0
  if not id or id <= 0 then
    aviso_unico("spawn", "nao consegui criar a party do outro jogador")
    return nil
  end
  tropasFantasma = nil
  ajustar_tropas(id, n)
  game.party_set_faction(id, c.fac_neutral)
  game.party_set_ai_behavior(id, c.ai_bhvr_hold)
  game.party_set_name(id, nome)
  pcall(game.party_set_slot, id, 908, 7347)    -- v48: marca (o nome agora e o do personagem e pode mudar)
  pcall(game.party_set_ai_initiative, id, 0)   -- v44: so vai aonde mandamos (nao persegue nem foge de ninguem)
  icone_fantasma(id)
  ghostNome = nome
  log("party do outro jogador criada (id " .. tostring(id) .. ", nome '" .. nome .. "')")
  return id
end

-- move a party fantasma de forma suave ate a ultima posicao recebida (chamada a cada quadro)
local function suavizar(andandoPelaIA)
  local agora = getTime()
  local dt = agora - ultimoFrame
  ultimoFrame = agora
  if andandoPelaIA then return end                -- v44: a IA esta levando a party (CO.fantasma_andar)
  if not (ghost and alvo and atual) then return end
  if not fantasma_vivo() then                     -- o mundo foi recarregado: esquece a party antiga
    ghost = nil
    alvo, atual = nil, nil
    return
  end
  local dx, dy = alvo.x - atual.x, alvo.y - atual.y
  if math.sqrt(dx * dx + dy * dy) > 3 then      -- longe demais (ex.: viagem rapida): vai direto
    atual.x, atual.y = alvo.x, alvo.y
  else
    local f = math.min(1, math.max(0, dt) / 1000 * 10)
    atual.x = atual.x + dx * f
    atual.y = atual.y + dy * f
  end
  game.party_set_position(ghost, game.pos.new({ o = vector3.new({ x = atual.x, y = atual.y, z = 0 }) }))
end

local limpezaFeita = false

-- ---------------------------------------------------------------------------------
-- FASE 4c: o personagem do PC2 vem de um perfil guardado no proprio PC2.
--   coop_perfil.txt (na pasta lua) e criado pelo coop_criar_personagem.py (origem, nome).
--   Ao entrar em qualquer mundo como cliente, o perfil e aplicado ao trp_player;
--   depois o jogo regrava o arquivo a cada 10 s com a evolucao (atributos, skills, armas, pontos, xp).
--   O rosto e o corpo continuam os do host (copiados do save).
-- ---------------------------------------------------------------------------------
local PERFIL_ARQ = "coop_perfil.txt"
local PERFIL_INTERVALO = 10 * 1000
local perfilEstado = "esperando"    -- esperando | aplicado | sem_perfil | erro | bloqueado
local perfilQuando = nil
local perfilBase = nil              -- perfil lido do arquivo (id, nome, sexo, origem)
local perfilUltimoTexto = nil
local perfilExtra = nil             -- v45: funcao (definida la embaixo) com as linhas de ouro/itens/bandeira do perfil
local perfilProximoSave = nil
local perfilErroLogado = false

local PF_SKILLS = { "ironflesh", "power_strike", "power_throw", "power_draw", "weapon_master", "shield",
  "athletics", "riding", "horse_archery", "looting", "trainer", "tracking", "tactics", "pathfinding",
  "spotting", "inventory_management", "wound_treatment", "surgery", "first_aid", "engineer",
  "persuasion", "prisoner_management", "leadership", "trade" }
local PF_ATRIBUTOS = { { "strength", 0 }, { "agility", 1 }, { "intelligence", 2 }, { "charisma", 3 } }
local PF_PROFS = { { "one_handed_weapon", 0 }, { "two_handed_weapon", 1 }, { "polearm", 2 },
  { "archery", 3 }, { "crossbow", 4 }, { "throwing", 5 } }

local PF_REG_FACE = 7           -- registradores de string 7 e 8: leitura do rosto (conjuntos 0 e 1)

local function pf_num(v, padrao)
  local n = tonumber(v)
  if n == nil then return padrao end
  return math.floor(n)
end

-- id de atributo/arma: usa a constante de lua\msfiles se existir, senao o valor padrao do jogo
local function pf_id(prefixo, nome, reserva)
  local v = game.const[prefixo .. nome]
  if v == nil then return reserva end
  return v
end

local function pf_ids_skills()
  local ids, faltam = {}, {}
  for _, nome in ipairs(PF_SKILLS) do
    local id = game.const["skl_" .. nome]
    if id == nil then faltam[#faltam + 1] = "skl_" .. nome else ids[nome] = id end
  end
  if #faltam > 0 then
    error("faltam constantes de skills em lua\\msfiles: " .. table.concat(faltam, ", "))
  end
  return ids
end

-- cada tropa tem dois conjuntos de chaves de rosto (alt 0 e 1): lemos e gravamos os dois
local function face_ler(alt)
  local reg = PF_REG_FACE + alt
  game.str_store_troop_face_keys(reg, game.const.trp_player, alt)
  local v = game["s" .. reg]
  if type(v) == "string" and v ~= "" and not v:find("[\r\n]") then return v end
  return nil
end

-- rosto padrao do jogo nativo (o mesmo codigo do "player" e do perfil feminino no module_troops.py)
local PF_FACE_PADRAO = "0x000000018000000136db6db6db6db6db00000000001db6db0000000000000000"

-- sexo = pele do personagem (troop_set_type), igual ao que o jogo nativo faz na criacao.
-- E funcional (afeta dialogos e reacoes), nao so visual. Retorna true se a pele mudou.
local function aplicar_sexo(p)
  if p.sexo ~= "f" and p.sexo ~= "m" then return false end
  local t = game.const.trp_player
  local quer = (p.sexo == "f") and 1 or 0
  local atual = game.troop_get_type(0, t)
  if atual == quer then return false end
  game.troop_set_type(t, quer)
  log("perfil: sexo do personagem ajustado para " .. ((quer == 1) and "feminino" or "masculino"))
  return true
end

local function aplicar_face(p, sexoMudou)
  local t = game.const.trp_player
  -- o rosto salvo so vale se foi feito na pele do sexo atual (perfis antigos sem "face_sexo" valem)
  local salvoServe = (p.face ~= nil) and (p.face_sexo == nil or p.face_sexo == p.sexo)
  local resultado = {}
  for alt = 0, 1 do
    local f = nil
    if salvoServe then
      f = p.face
      if alt == 1 then f = p.face2 end
    elseif sexoMudou or p.face ~= nil then
      f = PF_FACE_PADRAO                  -- pele trocada (ou rosto de outro sexo): rosto padrao do jogo
    end
    if type(f) == "string" and f ~= "" then
      -- texto direto (igual ao troop_set_name); so se der erro tenta pelo registrador
      local ok = pcall(game.troop_set_face_keys, t, f, alt)
      if not ok then
        game["s" .. (PF_REG_FACE + alt)] = f
        ok = pcall(game.troop_set_face_keys, t, PF_REG_FACE + alt, alt)
      end
      local ok2, lido = pcall(face_ler, alt)
      resultado[#resultado + 1] = "alt" .. alt .. ": " .. (salvoServe and "salvo " or "padrao ") ..
                                  (ok and "aplicou" or "FALHOU") ..
                                  ", releitura " .. ((ok2 and lido == f) and "confere" or "DIFERE")
    end
  end
  if #resultado == 0 then
    log("perfil: sem rosto salvo no arquivo (fica o do host)")
  else
    log("perfil: rosto -> " .. table.concat(resultado, " | "))
  end
end

local function aplicar_perfil(p)
  local c = game.const
  local t = c.trp_player
  if t == nil then error("trp_player ausente em lua\\msfiles") end
  local skl = pf_ids_skills()

  -- xp primeiro (so sobe; nao ha como baixar). Pontos de level-up automaticos sao sobrescritos no fim.
  local xp = pf_num(p.xp, 0)
  if xp > 0 then
    local atual = game.troop_get_xp(0, t)
    if atual and xp > atual then game.add_xp_to_troop(xp - atual, t) end
  end

  if p.nome and p.nome ~= "" then game.troop_set_name(t, p.nome) end

  for _, a in ipairs(PF_ATRIBUTOS) do
    local v = pf_num(p["a_" .. a[1]], nil)
    if v then game.troop_set_attribute(t, pf_id("ca_", a[1], a[2]), v) end
  end
  for _, nome in ipairs(PF_SKILLS) do
    local v = pf_num(p["s_" .. nome], nil)
    if v then game.troop_set_skill(t, skl[nome], v) end
  end
  for _, w in ipairs(PF_PROFS) do
    local v = pf_num(p["p_" .. w[1]], nil)
    if v then game.troop_set_proficiency(t, pf_id("wpt_", w[1], w[2]), v) end
  end
  game.troop_set_skill_points(t, pf_num(p.pts_skill, 0))
  game.troop_set_attribute_points(t, pf_num(p.pts_attr, 0))
  game.troop_set_proficiency_points(t, pf_num(p.pts_prof, 0))

  local oks, mudou = pcall(aplicar_sexo, p)
  if not oks then
    log("perfil: nao consegui aplicar o sexo: " .. tostring(mudou))
    mudou = false
  end
  local okf, errf = pcall(aplicar_face, p, mudou)
  if not okf then log("perfil: nao consegui aplicar o rosto: " .. tostring(errf)) end
end

-- le o estado atual do trp_player e monta o texto do arquivo de perfil
local function coletar_texto(base)
  local c = game.const
  local t = c.trp_player
  local skl = pf_ids_skills()
  local L = { "versao=1", "id=" .. tostring(base.id), "nome=" .. tostring(base.nome or ""),
              "sexo=" .. tostring(base.sexo or "m"), "origem=" .. tostring(base.origem or "") }
  if base.mundo and base.mundo ~= "" then L[#L + 1] = "mundo=" .. tostring(base.mundo) end   -- v93: vinculo
  local xp = game.troop_get_xp(0, t) or 0
  local xpSalvo = pf_num(base.xp, 0)
  if xpSalvo > xp then xp = xpSalvo end
  L[#L + 1] = "xp=" .. tostring(xp)
  for _, a in ipairs(PF_ATRIBUTOS) do
    local v = game.store_attribute_level(0, t, pf_id("ca_", a[1], a[2]))
    if not v or v < 1 then error("leitura de atributo invalida (" .. a[1] .. ")") end
    L[#L + 1] = "a_" .. a[1] .. "=" .. tostring(v)
  end
  for _, nome in ipairs(PF_SKILLS) do
    local v = game.store_skill_level(0, skl[nome], t)
    if not v then error("leitura de skill invalida (" .. nome .. ")") end
    L[#L + 1] = "s_" .. nome .. "=" .. tostring(v)
  end
  for _, w in ipairs(PF_PROFS) do
    local v = game.store_proficiency_level(0, t, pf_id("wpt_", w[1], w[2]))
    if not v then error("leitura de proficiencia invalida (" .. w[1] .. ")") end
    L[#L + 1] = "p_" .. w[1] .. "=" .. tostring(v)
  end
  for alt = 0, 1 do
    local okf, v = pcall(face_ler, alt)
    if okf and v then L[#L + 1] = (alt == 0 and "face=" or "face2=") .. v end
  end
  local okt, tipo = pcall(function() return game.troop_get_type(0, t) end)
  if okt and tipo then L[#L + 1] = "face_sexo=" .. ((tipo == 1) and "f" or "m") end
  L[#L + 1] = "pts_skill=" .. tostring(game.troop_get_skill_points(0, t) or 0)
  L[#L + 1] = "pts_attr=" .. tostring(game.troop_get_attribute_points(0, t) or 0)
  L[#L + 1] = "pts_prof=" .. tostring(game.troop_get_proficiency_points(0, t) or 0)
  if perfilExtra then                                   -- v45: ouro, inventario e bandeira sao do personagem
    local okE, extra = pcall(perfilExtra, base)
    if okE and type(extra) == "table" then
      for _, linha in ipairs(extra) do L[#L + 1] = linha end
    end
  end
  return table.concat(L, "\r\n") .. "\r\n"
end

local function salvar_perfil()
  -- v93: o personagem fica no arquivo DO MUNDO (coop_perfil_m<id>.txt), escolhido ao entrar (PERFIL_ATUAL)
  local arq = PERFIL_ATUAL or PERFIL_ARQ
  -- se o arquivo foi trocado ou apagado fora do jogo (criador de personagem), nao sobrescreve
  local atual = ler_pares(arq)
  if atual.id ~= tostring(perfilBase.id) then
    perfilEstado = "bloqueado"
    log("perfil: o arquivo mudou fora do jogo; nao vou sobrescrever. Feche e abra o jogo para usar o novo perfil.")
    return
  end
  local texto = coletar_texto(perfilBase)
  if texto ~= perfilUltimoTexto then
    escrever(arq, texto)
    perfilUltimoTexto = texto
    local f0 = texto:match("face=([^\r\n]*)")
    local f2 = texto:match("face2=([^\r\n]*)")
    log("perfil: progresso salvo em " .. arq .. " | rosto0 " ..
        (f0 and (#f0 .. " car. " .. f0:sub(1, 16)) or "NAO LIDO") .. " | rosto1 " ..
        (f2 and (#f2 .. " car. " .. f2:sub(1, 16)) or "NAO LIDO"))
  end
end

local function perfil_reiniciar()
  perfilEstado = "esperando"; perfilQuando = nil; perfilBase = nil
  perfilUltimoTexto = nil; perfilProximoSave = nil; perfilErroLogado = false
  PERFIL_ATUAL, PERFIL_MOTIVO = nil, nil
end

local function perfil_tick()
  local agora = getTime()
  if perfilEstado == "esperando" then
    perfilQuando = perfilQuando or (agora + 3000)      -- ~3 s depois do mundo carregar
    if agora < perfilQuando then return end
    -- v93: cada personagem do PC2 e de UM mundo. coop_perfil_escolher (la embaixo) acha o deste mundo ou vincula o
    -- personagem novo (criado no criador) a ele; sem personagem ou sem id do mundo: nada e aplicado
    local okE, arq, motivo = pcall(coop_perfil_escolher)
    if not okE then arq, motivo = nil, "erro: " .. tostring(arq) end
    if not arq then
      perfilEstado, PERFIL_MOTIVO = "sem_perfil", motivo
      log("perfil: nenhum personagem para este mundo (" .. tostring(motivo) .. "); o PC2 fica parado ate resolver")
      return
    end
    PERFIL_ATUAL = arq
    local p = ler_pares(arq)
    if not p.versao then
      perfilEstado, PERFIL_MOTIVO = "sem_perfil", "arquivo vazio"
      log("perfil: " .. arq .. " esta vazio; o PC2 fica parado ate resolver")
      return
    end
    local ok, err = pcall(aplicar_perfil, p)
    if not ok then
      perfilEstado = "erro"
      log("perfil: falhou ao aplicar: " .. tostring(err))
      return
    end
    local ok2, texto = pcall(coletar_texto, p)
    perfilBase = p
    local salvoOk = p.face and p.face_sexo and (p.face_sexo == p.sexo)
    perfilUltimoTexto = (ok2 and salvoOk) and texto or nil   -- senao a 1a gravacao registra rosto e sexo
    perfilEstado = "aplicado"
    perfilProximoSave = agora + PERFIL_INTERVALO
    -- v72: a party principal vem do save do host com o nome do PC1 ("rick"): no PC2 ela passa a ter o nome do
    -- personagem do PC2 (dica do mapa, "caravana fugindo de ...", relatorios)
    pcall(game.str_store_troop_name, 5, game.const.trp_player)
    local meuNome = tostring(game.s5 or "")
    if meuNome ~= "" then pcall(game.party_set_name, game.const.p_main_party, meuNome) end
    log("perfil: aplicado '" .. tostring(p.nome) .. "' (origem " .. tostring(p.origem) .. "; arquivo " .. arq ..
        "); party principal: '" .. meuNome .. "'")
    if not ok2 then log("perfil: aviso, nao consegui reler os valores apos aplicar: " .. tostring(texto)) end
  elseif perfilEstado == "sem_perfil" then
    -- v93: procura de novo a cada 10 s (o jogador pode criar o personagem no launcher com o jogo aberto)
    if agora >= (PERFIL_RETRY_T or 0) then
      PERFIL_RETRY_T = agora + 10000
      local okE, arq, motivo = pcall(coop_perfil_escolher)
      if okE and arq and ler_pares(arq).versao then
        log("perfil: achei um personagem para este mundo (" .. arq .. "); aplicando")
        perfilEstado, perfilQuando = "esperando", agora
      elseif okE then
        PERFIL_MOTIVO = motivo or PERFIL_MOTIVO
      end
    end
  elseif perfilEstado == "aplicado" then
    if agora >= perfilProximoSave then
      perfilProximoSave = agora + PERFIL_INTERVALO
      local ok, err = pcall(salvar_perfil)
      if not ok and not perfilErroLogado then
        perfilErroLogado = true
        log("perfil: falhou ao salvar o progresso: " .. tostring(err))
      end
    end
  end
end

-- Salvamento automatico a cada 5 minutos de jogo real, no mapa.
-- A party do outro jogador e retirada antes, para nao ir para dentro do save (ela volta no proximo instante).
local INTERVALO_AUTOSAVE = 5 * 60 * 1000
local proximoAutoSave = nil
local errosAutoSave = 0

local function autosave()
  if ghost and fantasma_vivo() then remover_seguro(ghost) end
  ghost = nil
  alvo, atual = nil, nil
  if COOP_GADO then pcall(COOP_GADO.limpar) end                  -- v121: imagens do gado do outro jogador
  if COOP_XJ then pcall(COOP_XJ.limpar) end                      -- 3-4 jogadores (CO vem mais abaixo)
  if COOP_YAMA and COOP_YAMA.varrer_tudo then pcall(COOP_YAMA.varrer_tudo, "antes do salvamento") end   -- [yama-1]
  local ok, err = pcall(game.auto_save)
  if ok then
    log("salvamento automatico feito")
  elseif errosAutoSave < 3 then
    errosAutoSave = errosAutoSave + 1
    log("salvamento automatico falhou: " .. tostring(err))
  end
end
-- ---------------------------------------------------------------------------------
-- EXPERIMENTO DE TEMPO v2 (so roda se existir  lua\coop_exp_tempo.txt ; apague o arquivo para desligar)
-- Registra a cada 2 s: quantos ticks do mundo houve, a data do jogo (em horas), a taxa em horas de jogo
-- por segundo real e se Espaco/Ctrl estao apertados. Tambem registra cada clique em Espaco.
-- Uma linha com dt grande (ou a falta de linhas) mostra quando o mundo NAO esta dando ticks (menus, batalha).
-- Se o arquivo contiver a palavra "bloquear", tambem tenta ignorar Espaco/Ctrl (omit_key_once).
-- ---------------------------------------------------------------------------------
local expAtivo = nil
local expBloquear = false
local expT0, expTicks, expData0 = nil, 0, nil

local function exp_tecla(cod)
  local ok, v = pcall(game.key_is_down, cod)
  if not ok then return "?" end
  if v == true then return "1" end
  if v == false or v == nil then return "0" end
  return tostring(v)
end

local function exp_tempo(data)
  if expAtivo == nil then
    local txt = ler("coop_exp_tempo.txt")
    expAtivo = (txt ~= nil)
    if expAtivo then
      expBloquear = (txt:find("bloquear") ~= nil)
      log("experimento de tempo v2 ATIVO" .. (expBloquear and " (tentando bloquear Espaco/Ctrl)" or "") ..
          "; apague coop_exp_tempo.txt para desligar")
    end
  end
  if not expAtivo then return end
  local agora = getTime()
  local d = tonumber(data) or 0
  expTicks = expTicks + 1
  if expBloquear then
    pcall(game.omit_key_once, 57)
    pcall(game.omit_key_once, 29)
    pcall(game.omit_key_once, 157)
  end
  local okc, clicado = pcall(game.key_clicked, 57)
  if okc and clicado == true then log(string.format("tempo: ESPACO apertado | data %.3fh", d)) end
  if not expT0 then
    expT0, expData0, expTicks = agora, d, 0
    return
  end
  if agora - expT0 >= 2000 then
    local dt = (agora - expT0) / 1000
    log(string.format("tempo: dt=%.1fs ticks=%d data=%.3fh (%+.3fh) taxa=%.2fh/s espaco=%s ctrl=%s/%s",
        dt, expTicks, d, d - expData0, (d - expData0) / dt, exp_tecla(57), exp_tecla(29), exp_tecla(157)))
    expT0, expData0, expTicks = agora, d, 0
  end
end

-- ---------------------------------------------------------------------------------
-- RELOGIO E AUTORIDADE DO MUNDO (fase 4)
-- Cada PC mede o ritmo do proprio relogio de jogo (horas de jogo por segundo real) e manda isso ao outro
-- junto com a posicao. Medido no jogo: normal = 0,25 h/s, Ctrl+Espaco = 2,5 h/s, pausa/menu/batalha = 0.
-- Autoridade = quem esta com o relogio ANDANDO em ritmo normal; o host tem prioridade.
--   host andando                      -> autoridade "host"
--   host parado ha >= 3 s, cliente andando -> autoridade "cliente"
--   nenhum andando                    -> "nenhum" (o mundo esta parado de fato)
-- Quem esta acelerado (> 0,40 h/s) nao conta como andando. Durante batalha o Lua nao recebe ticks:
-- as mensagens param e o outro lado percebe pela falta de noticias.
-- Por enquanto so registra no log; a replicacao do mundo vira em cima disso.
-- ---------------------------------------------------------------------------------
local REL_JANELA = 500            -- ms entre medidas do ritmo
local REL_ANDANDO = 0.05          -- h/s: acima disso o relogio esta andando
local REL_RAPIDO = 0.40           -- h/s: acima disso esta acelerado
local REL_TOLERANCIA = 3000       -- ms sem andar (ou sem noticias) ate perder a autoridade

local relRef = nil                -- medida anterior { t, d }
local relEstado = "parado"        -- meu estado: parado | andando | rapido
local relTaxa = 0
local relUltimoAndando = nil
local peerEstado, peerTaxa, peerUltimoAndando, ultimoClkMsg = nil, 0, nil, nil
local autoridade = "nenhum"

local function rel_classificar(taxa)
  if taxa >= REL_RAPIDO then return "rapido" end
  if taxa >= REL_ANDANDO then return "andando" end
  return "parado"
end

local relLimpo = false            -- ja reiniciei desde a ultima vez que estive conectado (evita reiniciar 90x por segundo)
local function rel_reiniciar()
  if relLimpo then return end
  relLimpo = true
  relRef, relEstado, relTaxa, relUltimoAndando = nil, "parado", 0, nil
  peerEstado, peerTaxa, peerUltimoAndando = nil, 0, nil
  ultimoClkMsg = ler("coop_in.txt")   -- a ultima mensagem do arquivo e da conexao ANTERIOR: nao conta como batimento novo
  if autoridade ~= "nenhum" then
    log("autoridade: " .. autoridade .. " -> nenhum (sem conexao ou mundo novo)")
    autoridade = "nenhum"
  end
end

local function relogio_amostra(agora, data)
  local d = tonumber(data) or 0
  if not relRef then relRef = { t = agora, d = d }; return end
  if agora - relRef.t < REL_JANELA then return end
  local dt = (agora - relRef.t) / 1000
  if dt > 2.0 then
    -- amostra muito espacada: o mundo ficou sem ticks (batalha/menu); recomeca a medir
    relEstado = "parado"
    relTaxa = 0
    relRef = { t = agora, d = d }
    return
  end
  relTaxa = (d - relRef.d) / dt
  if relTaxa < 0 then relTaxa = 0 end
  local novo = rel_classificar(relTaxa)
  if novo ~= relEstado then
    log(string.format("relogio: %s -> %s (%.2f h/s)", relEstado, novo, relTaxa))
    relEstado = novo
  end
  if novo == "andando" then relUltimoAndando = agora end
  relRef = { t = agora, d = d }
end

local repDono = "host"
local function calcular_autoridade(agora, papel)
  local eu = relUltimoAndando ~= nil and (agora - relUltimoAndando) < REL_TOLERANCIA
  local outro = peerUltimoAndando ~= nil and (agora - peerUltimoAndando) < REL_TOLERANCIA
  local hostAnda, clienteAnda
  local novo = "nenhum"
  -- v135: relogios independentes. O dono parou o tempo e disse isso (|mov|0): nao espera os 3 s da falta de noticias
  local donoEu = repDono == papel
  local _, outroMov = coop_seg_segue()                     -- (global: a tabela CO so existe mais abaixo)
  if donoEu then
    if outro and not outroMov then outro = false end
  elseif outro and not outroMov and agora - peerUltimoAndando >= 1200 then outro = false end
  if papel == "host" then hostAnda, clienteAnda = eu, outro else hostAnda, clienteAnda = outro, eu end
  if hostAnda and clienteAnda then novo = repDono == "join" and "cliente" or "host"
  elseif hostAnda then novo = "host" elseif clienteAnda then novo = "cliente" end
  if novo ~= autoridade then
    log(string.format("autoridade: %s -> %s | host %s, cliente %s | eu %s (%.2f h/s), outro %s (%.2f h/s)",
        autoridade, novo, hostAnda and "andando" or "parado", clienteAnda and "andando" or "parado",
        relEstado, relTaxa, tostring(peerEstado or "sem noticias"), peerTaxa))
    autoridade = novo
  end
end

-- ---------------------------------------------------------------------------------
-- REPLICA DO MUNDO, 4.2a: POSICOES DOS GRUPOS (lordes, exercitos, caravanas, bandidos...)
-- Quem e a autoridade (veja acima) manda, ~4 vezes por segundo, as posicoes que mudaram; o outro PC aplica.
-- Cada grupo vai com um "hash do nome": so e aplicado se o grupo de mesmo id no outro PC tem o mesmo nome
-- (protege contra ids reaproveitados / grupos criados so de um lado). A cada 10 s vai um snapshot completo.
-- Por enquanto so POSICAO (a IA local do outro PC continua rodando e e corrigida a cada snapshot).
--
-- DONO DO ESTADO x AUTORIDADE: a autoridade (acima) diz quem tem o RELOGIO andando; o dono do estado e quem tem
-- o mundo mais ATUAL e por isso e o unico que envia. Os dois nao sao a mesma coisa: quem volta de uma batalha
-- tem o relogio andando, mas o mundo VELHO. Ele so vira dono depois de receber o mundo completo do dono atual
-- (pedido -> snapshot completo -> assume, com epoca+1) ou, se o dono sumiu (batalha/menu), se o seu mundo ja
-- estava em dia com o que o dono anunciou por ultimo.
-- Canal: coop_snap_out.txt / coop_snap_in.txt (helper, mensagens "S|").
-- ---------------------------------------------------------------------------------
local REP_ENVIO = 250              -- ms entre snapshots (so o que mudou)
local REP_KEYFRAME = 3000          -- ms entre snapshots completos (limita a deriva da IA local do PC que recebe)
local REP_REVARRER = 1500          -- ms entre varreduras da lista de grupos ativos
local REP_MAXID = 3000
local REP_PASSO = 200              -- ids examinados por tick durante a varredura
local REP_LEITURA = 100            -- ms entre leituras do canal
local REP_ATENCAO2 = 3.0 * 3.0        -- grupos a menos de 3 unidades de mim: se sumirem, fui eu que destrui (avisa o dono)
local REP_FATIA_APLICAR = 40          -- entradas de snapshot aplicadas por tick (espalha o trabalho: menos travadinhas)
local REP_FATIA_MONTAR = 80           -- grupos lidos por tick ao montar um snapshot
local REP_RESPEITO2 = 0.8 * 0.8
local REP_RESPEITO = 0.8           -- unidades do mapa: grupos tao perto do meu nao sao movidos (encontro em andamento)

local repLista = {}                -- grupos candidatos { id, h }
local repScan = nil                -- varredura em andamento { prox, nova }
local repProxScan = 0
local repEnviado = {}              -- id -> "qx,qy" enviado por ultimo
local repSeq = 0
local repUltEnvio, repUltKey, repUltLeitura = 0, 0, 0
local repUltimoIn = {}            -- arquivo -> ultima entrada ja lida
local repEraDono = false
repDono = "host"                   -- (local declarado antes do calcular_autoridade) quem detem o estado mais recente: "host" ou "join"
local repEpoca = 0                 -- sobe 1 a cada troca de dono
local repVersaoAplicada = 0        -- seq do ultimo snapshot aplicado (nesta epoca)
local repLacuna = 0                -- snapshots perdidos desde o ultimo completo (grande = meu mundo nao esta em dia)
local repPedido = false            -- estou pedindo o mundo completo ao dono
local repPedidoEm = 0
local repKForcado = false          -- o outro pediu: o proximo snapshot e completo
local repPeer = { dono = nil, epoca = 0, versao = 0, req = 0, t = -100000 }
local repAvisoAtrasado = 0
local repComuns = {}                -- grupos que existem nos dois mundos (id -> hash do nome), vistos num snapshot completo
local repMaxFixa = nil             -- maior id de grupo predefinido no modulo; so acima disso o grupo e dinamico (removivel)
local repListaOk = false           -- a lista de grupos foi varrida depois que virei dono (so assim o snapshot completo vale como "lista completa")
local repAvisoRemocao = false
local repMaxFixaTentou = false
local repHoldIgnorado = (ler("coop_exp_hold.txt") ~= nil)   -- o modo "segurar" foi removido (congelava o mundo)
local repMortos = {}               -- grupos que morreram aqui (dono): { id, h, t }, reenviados por 3 s
local repTipoMov = {}               -- diagnostico: tipo de grupo -> quantos mudaram de posicao nos ultimos 10 s (so o dono conta)
local function rv_novo()
  -- perto: grupos perto de mim; eventos: destruicoes a avisar
  -- cor: correcao de posicao em andamento (id -> erro restante); ia: ultima IA recebida (id -> texto)
  -- v109: viz = grupos perto de mim (vigiados), caca = os que me perseguem (id -> hash), cacaFim = quando pararam
  -- v110: mv = velocidade de cada grupo (id -> x, y, t, vx, vy), lat = atraso calibrado (ms)
  return { perto = {}, eventos = {}, evT = 0, vigiaT = 0, cor = {}, ia = {}, viz = {}, caca = {}, cacaFim = {}, cacaT = 0, cacaTxt = "",
           mv = {}, lat = 300, latN = 0, gu = {}, segue = {} }        -- v125: gu = grupos guiados, segue = me seguem por ordem
end
local RV = rv_novo()
local repTarefa = nil              -- snapshot recebido, sendo aplicado aos poucos { entradas, idx, visto, ... }
local repMont = nil                -- snapshot sendo montado aos poucos (dono)
local repPapel = "host"            -- meu papel, atualizado pelo replica_tick (os passos por tick usam)
local repTicks, repTickT0, repTickN0, repTickBaixo = 0, 0, 0, false
local repMigalhaT = 0
local repErroLogado = false
local repStats = { env = 0, key = 0, rec = 0, ap = 0, nome = 0, ign = 0, perto = 0, ultLog = 0, pedidos = 0, trocas = 0, anex = 0, solt = 0, rem = 0, pulo = 0, evenv = 0, evrec = 0,
                   ia = 0, dorm = 0, acord = 0, cons = 0, dipl = 0, feudo = 0, parcial = 0, suave = 0 }
-- v39: estado e funcoes novas ficam nesta tabela (o arquivo esta perto do limite de 200 variaveis locais do Lua)
local CO = {
  cur = 1, posT = -100000, jog = {}, rep = {}, tent = {}, scr = nil, band = nil, reinos = nil, iac = {}, suT = 0,
  replica_inputs = { "coop_snap_in.txt", "coop_x_event_3.txt", "coop_x_event_4.txt" },
  BL_DIST = 200,                  -- v106: distancia minima entre os dois exercitos no comeco da batalha (m)
  SLOT_MEU = 40,                  -- v106: slot de agente = 1 nos meus soldados (painel de ordens conta como "Nos")
  COR_RAPIDEZ = 6,                -- correcao suave: fracao do erro corrigida por segundo (6 = ~0,17 s para 63%)
  COR_RAPIDO = 8,                 -- v109: idem com o relogio andando (erro medio de grupo perto: ~0,3 s em vez de teleporte)
  COR_MIN_ANDANDO = 0.15,         -- (nao usado desde a v41; ver COR_PULO_ANDANDO)
  COR_PULO_ANDANDO = 1.0,         -- relogio andando, grupo perto: erro abaixo disso fica com a simulacao local (anda); acima, corrige de uma vez
  COR_MIN_PARADO = 0.01,          -- relogio parado: quase todo erro e interpolado (nada anda sozinho aqui)
  COR_SALTO = 3.0,                -- erro acima disso: vai direto (teleporte de verdade)
  COR_VISTA2 = 30 * 30,           -- so grupos ate esta distancia de mim sao suavizados; os longe vao direto (ninguem ve)
  SL = 900,                       -- slots 900..905 do grupo: dormindo, comportamento, objeto, alvo x, alvo y, iniciativa
  R2 = 28 * 28,                   -- bandidos a mais que isso (~Praven -> Suno) de TODOS os jogadores ficam parados
  R2ACORDA = 24 * 24,             -- e acordam a menos que isso (folga para nao ficar liga/desliga na borda)
  OBJ = { [1] = true, [3] = true, [4] = true, [5] = true, [7] = true, [10] = true, [11] = true },   -- comportamentos com grupo-alvo
  PONTO = { [2] = true, [6] = true },                                                                -- comportamentos com ponto-alvo
}

-- v105: a conexao com o outro jogador (pelo auxiliar). nil = arquivo lido pela metade (sem resposta agora)
function CO.conexao_ok()
  local st = ler_pares("coop_status.txt")
  if not st.beat then return nil end
  return auxiliar_vivo(st) and st.peer == "1"
end

local function rep_hash(str)
  local h = 0
  for i = 1, #str do h = (h * 31 + str:byte(i)) % 65521 end
  return h
end

-- v111: "e o mesmo grupo nos dois PCs?" nao usa mais o NOME do grupo: o nome sai no idioma de cada jogo ("Tropas de
-- Conde X" no PC1 em portugues, "Count X's Party" no PC2 em ingles) e todo grupo criado durante a sessao ficava sem
-- replica (no log: "nome diferente" 100+ a cada 10 s) e depois pulava. Agora: modelo do grupo + heroi que o lidera.
CO.ident_cache = {}
function CO.ident(id)
  local okT, t = pcall(game.party_get_template_id, 0, id)
  t = okT and tonumber(t) or -1
  local okM, tm = pcall(game.party_get_slot, 0, id, 918)            -- v123: copia feita com outro modelo: vale o do dono
  if okM and (tonumber(tm) or 0) > 0 then t = tonumber(tm) - 1 end
  local okS, s = pcall(game.party_stack_get_troop_id, 0, id, 0)
  s = okS and tonumber(s) or -1
  local okL, lm = pcall(game.party_get_slot, 0, id, 919)
  if okL and (tonumber(lm) or 0) > 0 then s = tonumber(lm) - 1
  elseif s >= 0 then
    local okH, heroi = pcall(game.troop_is_hero, s)
    if not (okH and heroi == true) then s = -1 end            -- soldado comum na frente muda com as baixas: nao conta
  end
  -- v116: grupo SEM heroi na frente (aldeoes, caravanas): modelo + vila/cidade de origem + faccao. Cada PC cria os
  -- seus aldeoes (o gatilho de 24 h roda nos dois) e os numeros de grupo coincidem: so pelo modelo, os "Agricultores"
  -- de uma vila no PC1 eram tratados como os de OUTRA vila no PC2 (no teste: 9 contra 10 pessoas, cor de outra
  -- faccao). Agora so contam como o mesmo grupo se a origem e a faccao batem
  local extra = ""
  if s < 0 then
    local okC, casa = pcall(game.party_get_slot, 0, id, 123)        -- slot_party_home_center
    local okF, fac = pcall(game.store_faction_of_party, 0, id)
    casa, fac = okC and tonumber(casa) or 0, okF and tonumber(fac) or -1
    -- o reino de cada jogador tem um numero diferente em cada PC (o meu / o "do outro"): os dois contam igual
    local c = game.const
    if fac >= 0 and (fac == c.fac_player_supporters_faction or fac == c.fac_coop_outro_reino) then fac = -5 end
    if casa > 0 or fac ~= -1 then extra = ":" .. casa .. ":" .. fac end
  end
  local k = t * 100000 + s
  if extra ~= "" then return rep_hash(t .. ":" .. s .. extra) end
  local h = CO.ident_cache[k]
  if not h then h = rep_hash(t .. ":" .. s); CO.ident_cache[k] = h end
  return h
end

function CO.ignore_previous_replica_inputs()
  for _, path in ipairs(CO.replica_inputs) do
    repUltimoIn[path] = ler(path)
  end
end
CO.ignore_previous_replica_inputs()

local repLimpo = false
local function replica_reiniciar()
  if repLimpo then return end
  repLimpo = true
  CO.guD = {}                                                   -- v125 (a ordem de cada grupo esta nos slots dele)
  repLista, repScan, repProxScan, repEnviado = {}, nil, 0, {}
  repUltKey, repEraDono, repErroLogado = 0, false, false
  repDono, repEpoca, repVersaoAplicada, repPedido, repKForcado, repLacuna = "host", 0, 0, false, false, 0
  repComuns, repListaOk = {}, false
  repTarefa, repMont, RV = nil, nil, rv_novo()
  CO.cur, CO.rep, CO.tent, CO.iac = 1, {}, {}, {}
  repPeer ={ dono = nil, epoca = 0, versao = 0, req = 0, t = -100000 }
  CO.ignore_previous_replica_inputs()
  if CO.esp_zerar then CO.esp_zerar(); CO.seg_zerar(); if not CO.noMenuPrincipal then CO.esp_marca(0) end end     -- v123 (no menu principal nao ha grupos)
end

-- migalha de pao: se o jogo travar/cair, o arquivo coop_ultimo.txt mostra a ultima operacao arriscada
local function rep_migalha(txt)
  escrever("coop_ultimo.txt", string.format("%s | t=%d | lua=%dKB\r\n", txt, getTime(), math.floor(collectgarbage("count"))))
end

-- maior id de grupo PREDEFINIDO no modulo (cidades, castelos, vilas e especiais): lido de msfiles/ID_parties.py.
-- Acima dele os grupos foram criados durante o jogo (lordes, bandidos, caravanas...): so esses podem ser removidos,
-- e so cidades/castelos (<= esse id) podem ser alvo de "anexar" (grupo dentro da cidade).
local function rep_max_fixa()
  if repMaxFixa then return repMaxFixa end
  if repMaxFixaTentou then return nil end
  repMaxFixaTentou = true
  for _, caminho in ipairs({ "msfiles/ID_parties.py", "msfiles\\ID_parties.py", "ID_parties.py" }) do
    local txt = ler(caminho)
    if txt then
      local maior = 0
      for linha in txt:gmatch("[^\r\n]+") do
        local n = linha:match("^p_[%w_]+%s*=%s*(%d+)")
        n = tonumber(n)
        if n and n > maior then maior = n end
      end
      if maior > 0 then
        repMaxFixa = maior
        log("replica: grupos predefinidos vao ate o id " .. maior .. " (lido de " .. caminho .. ")")
        return maior
      end
    end
  end
  log("replica: nao achei msfiles/ID_parties.py; sem ele NAO anexo grupos a cidades e NAO removo grupos destruidos")
  return nil
end

local function rep_registrar_morto(id, h, agora)
  for _, m in ipairs(repMortos) do
    if m.id == id then return end
  end
  repMortos[#repMortos + 1] = { id = id, h = h, t = agora }
end

-- =================================================================================
-- v39: IA ESPELHADA, BANDIDOS PARADOS, CONSERTO DE CARAVANAS/ALDEOES, DIPLOMACIA E FEUDOS
-- * O dono manda, junto com a posicao, a IA de cada grupo (comportamento + alvo + slots ai_state/ai_object).
--   Quem recebe copia essa IA: a simulacao local anda para o MESMO destino (substitui o "rumo" da v34/v38,
--   que deixava caravanas e aldeoes presos para sempre num ponto no meio do mapa: o modulo so da nova ordem
--   a eles quando chegam numa cidade/vila).
-- * Bandidos (todas as faccoes de foras-da-lei) longe dos dois jogadores ficam parados (hold) e acordam quando
--   alguem chega perto. Roda nos dois PCs com a mesma regra; a IA deles nao e espelhada.
-- * O dono conserta caravanas e aldeoes que ficaram presos (mundo salvo com a IA mexida pelas versoes antigas).
-- * Snapshots completos levam guerra/paz entre os reinos e dono/faccao de cada cidade, castelo e vila;
--   quem recebe aplica com os scripts do proprio modulo (msfiles/ID_scripts.py).
-- =================================================================================
-- ids de scripts/menus lidos de msfiles/ID_scripts.py e msfiles/ID_menus.py (o Lua nao recebe essas constantes)
CO.ids = {}
function CO.id(arquivo, nome)
  if game.const[nome] then return game.const[nome] end
  local T = CO.ids[arquivo]
  if not T then
    T = {}
    CO.ids[arquivo] = T
    for _, cam in ipairs({ "msfiles/" .. arquivo, "msfiles\\" .. arquivo }) do
      local txt = ler(cam)
      if txt then
        for n, v in txt:gmatch("([%a][%w_]*)%s*=%s*(%d+)") do T[n] = tonumber(v) end
        break
      end
    end
    if next(T) == nil then log("sem msfiles/" .. arquivo .. " (rode o copiar_msfiles.bat e copie a pasta lua\\msfiles)") end
  end
  return T[nome]
end

function CO.script(nome) return CO.id("ID_scripts.py", nome) end
function CO.menu(nome) return CO.id("ID_menus.py", nome) end

-- faccoes de bandidos (ladroes de todos os tipos, desertores)
function CO.bandidos()
  if CO.band then return CO.band end
  CO.band = {}
  for _, n in ipairs({ "fac_outlaws", "fac_deserters", "fac_mountain_bandits", "fac_forest_bandits", "fac_black_khergits" }) do
    if game.const[n] then CO.band[game.const[n]] = true end
  end
  return CO.band
end

function CO.eh_bandido(id)
  local ok, f = pcall(game.store_faction_of_party, 0, id)
  return ok and CO.bandidos()[f] == true
end

-- dono: traduz um grupo-alvo para o outro PC (-2 = o meu jogador, que la e o fantasma; -3 = o jogador de la, que aqui e o fantasma)
function CO.alvo_dono(v, ehSlot)
  if type(v) ~= "number" or v < 0 then return -1 end
  if v == game.const.p_main_party then
    if ehSlot then return -1 end            -- slot nunca preenchido vale 0: nao confundir com o jogador
    return -2
  end
  if ghost and v == ghost then return -3 end
  return v
end

-- receptor: traduz de volta; nil = alvo que nao existe (ou nao e o mesmo) aqui
function CO.alvo_local(o, principal)
  if CO.sou_extra() then                    -- 3-4 jogadores: -2/-3 sao o host e o jogador 2; o ghost aqui e o host
    if o == -2 then return CO.dono_real() == 1 and ghost or nil end
    if o == -3 then return CO.dono_real() == 2 and ghost or nil end
  end
  if o == -2 then return ghost end
  if o == -3 then return principal end
  if type(o) ~= "number" or o <= 0 then return nil end
  local maxFixa = rep_max_fixa()
  if maxFixa and o <= maxFixa then return o end
  if repComuns[o] then return o end
  return nil
end

-- dono: le a IA de um grupo -> comportamento, objeto, alvo x/y (centesimos), slot ai_state, slot ai_object
function CO.ler_ia(id)
  local okB, b = pcall(game.get_party_ai_behavior, 0, id)
  if not (okB and type(b) == "number") then return -1, -1, 0, 0, -1, -1 end
  local o, tx, ty = -1, 0, 0
  if CO.OBJ[b] then
    local ok, v = pcall(game.get_party_ai_object, 0, id)
    if ok then o = CO.alvo_dono(v, false) end
  elseif CO.PONTO[b] then
    if pcall(game.party_get_ai_target_position, 0, id) then
      tx = math.floor(game.pos0.o.x * 100 + 0.5)
      ty = math.floor(game.pos0.o.y * 100 + 0.5)
    end
  end
  local okS, s = pcall(game.party_get_slot, 0, id, 4)            -- slot_party_ai_state
  if not (okS and type(s) == "number") then s = -1 end
  local okO, so = pcall(game.party_get_slot, 0, id, 5)           -- slot_party_ai_object
  so = okO and CO.alvo_dono(so, true) or -1
  return b, o, tx, ty, s, so
end

-- receptor: copia a IA do dono (so mexe se estiver diferente, para nao reiniciar o caminho do grupo a toda hora)
function CO.espelhar(T, id, e)
  local b = e.b
  -- snapshot parcial com a mesma IA de antes: nada a conferir (o completo, a cada 3 s, confere tudo de novo)
  if RV.caca[id] then return end                 -- v109: me perseguindo: a IA daqui manda (o dono ja foi avisado)
  if not T.cheio and RV.ia[id] == e.iat then return end
  RV.ia[id] = e.iat
  if b == nil or b < 0 or CO.eh_bandido(id) then return end
  local o = nil
  if CO.OBJ[b] then
    o = CO.alvo_local(e.o, T.principal)
    if not o then return end
    local okA, ativo = pcall(game.party_is_active, o)
    if not (okA and ativo == true) then return end
  end
  local okB, bl = pcall(game.get_party_ai_behavior, 0, id)
  local muda = not (okB and bl == b)
  if not muda and o then
    local okO, ol = pcall(game.get_party_ai_object, 0, id)
    muda = not (okO and ol == o)
  end
  if not muda and CO.PONTO[b] then
    if pcall(game.party_get_ai_target_position, 0, id) then
      local dx, dy = game.pos0.o.x - e.tx, game.pos0.o.y - e.ty
      muda = (dx * dx + dy * dy) > 0.25
    else
      muda = true
    end
  end
  if muda then
    pcall(game.party_set_ai_behavior, id, b)
    if o then pcall(game.party_set_ai_object, id, o) end
    if CO.PONTO[b] then
      pcall(game.party_set_ai_target_position, id, game.pos.new({ o = vector3.new({ x = e.tx, y = e.ty, z = 0 }) }))
    end
    repStats.ia = repStats.ia + 1
  end
  CO.espelhar_slots(T, id, e)
end

function CO.espelhar_slots(T, id, e)
  -- slots da IA do modulo: assim a simulacao local decide a partir do mesmo estado (e quem vira dono continua dali)
  if e.s >= 0 then
    local ok, s = pcall(game.party_get_slot, 0, id, 4)
    if ok and s ~= e.s then pcall(game.party_set_slot, id, 4, e.s) end
  end
  local so = CO.alvo_local(e.so, T.principal)
  if so then
    local ok, s = pcall(game.party_get_slot, 0, id, 5)
    if ok and s ~= so then pcall(game.party_set_slot, id, 5, so) end
  end
end

-- =================================================================================
-- v109: PERSEGUICAO PRIORITARIA. No PC que so recebe o mundo, um grupo da IA que resolvia perseguir o jogador de la
-- (iniciativa do proprio jogo) brigava com a copia do dono, que mandava seguir viagem: andava atras do jogador e
-- teleportava de volta para o caminho do dono. Agora quem recebe avisa no batimento ("|cac|id:hash,...") e o dono
-- manda esse grupo perseguir o fantasma do outro jogador (neutro: nada de batalha la). So isso muda de lado.
-- =================================================================================
-- v111: o teste mostrou (1) so detectava quase colado e ligava/desligava (o grupo dava teleporte para longe a cada
-- "parou"), e (2) no dono "atacar o fantasma" virava BATALHA de verdade entre o lorde e o fantasma no mapa do PC1
-- (o fantasma e inimigo da Swadia). Agora: raio 20, comportamento atual 1 ou 4 com alvo = eu, so "parou" depois de
-- 2 s sem perseguir, e no dono o grupo SEGUE o fantasma (travel_to_party, iniciativa 0): anda atras, nunca ataca.
CO.CACA_PERTO2 = 20 * 20      -- (receptor) grupos ate esta distancia de mim sao vigiados
CO.CACA_SOLTA = 3000          -- (receptor) quando a perseguicao acaba, o grupo volta a copiar o dono por pelo menos isso
CO.CACA_PAROU = 4             -- (receptor) leituras seguidas (500 ms cada) sem perseguir para dizer que parou
CO.CACA_VALE = 2500           -- (dono) sem aviso novo por isso: a perseguicao acabou
CO.CACA_SALTO = 6.0           -- (receptor) grupo me perseguindo: so teleporta com erro acima disso
CO.cacaDono, CO.cacaFalhas = {}, 0

-- (receptor) a cada 500 ms: quais grupos perto de mim estao me perseguindo AGORA (comportamento atual do jogo)
function CO.caca_tick(agora)
  if agora - (RV.cacaT or 0) < 500 then return end
  RV.cacaT = agora
  local mp = game.const.p_main_party
  if not mp or CO.cacaFalhas >= 5 then RV.cacaTxt = ""; return end
  for id, v in pairs(RV.viz) do
    local okA, ativo = pcall(game.party_is_active, id)
    local fora = (agora - v.t > 3000) or not (okA and ativo == true)
    local caca = false
    if not fora and agora - (RV.cacaFim[id] or -1e9) >= CO.CACA_SOLTA then
      local okB, b = pcall(game.get_party_ai_current_behavior, 0, id)
      local okO, o = pcall(game.get_party_ai_current_object, 0, id)
      if okB and okO then
        b, o = tonumber(b), tonumber(o)
        caca = (b == 4 or b == 5 or (b == 1 and not RV.segue[id])) and o == mp       -- v125: 5 = fugindo de mim
      else
        CO.cacaFalhas = CO.cacaFalhas + 1
        if CO.cacaFalhas == 5 then log("replica: get_party_ai_current_behavior falhou; perseguicao prioritaria desligada: " .. tostring(b)) end
      end
    end
    if caca then
      if not RV.caca[id] then log(string.format("replica: grupo %d reage a mim (persegue ou foge); aviso o dono", id)) end
      if RV.gu[id] then CO.guia_soltar(id) end                -- v125
      RV.caca[id] = v.h
      v.nao = 0
    elseif RV.caca[id] and not fora and (v.nao or 0) + 1 < CO.CACA_PAROU then
      v.nao = (v.nao or 0) + 1                                -- v111: um instante sem perseguir nao encerra
    elseif RV.caca[id] then
      v.nao = 0
      RV.caca[id] = nil
      RV.cacaFim[id] = agora
      log(string.format("replica: grupo %d parou de me perseguir", id))
    end
    if fora then RV.viz[id] = nil end                       -- (apagar um campo existente durante o pairs e permitido)
  end
  local partes = {}
  for id, h in pairs(RV.caca) do partes[#partes + 1] = id .. ":" .. h end
  RV.cacaTxt = (#partes > 0) and ("|cac|" .. table.concat(partes, ",")) or ""
end

-- v110: (receptor) posicao PREVISTA do grupo agora: a do dono + velocidade x atraso. A velocidade sai de dois
-- snapshots seguidos do mesmo grupo; o atraso (RV.lat, ms) se calibra sozinho: e o quanto, em media, os grupos daqui
-- estao a frente da posicao recebida, na direcao em que andam. So com o relogio andando (parado ninguem anda).
CO.LAT_MAX = 1500
function CO.prever(T, id, e, lx, ly)
  local agora = T.agora or 0
  local mv = RV.mv[id]
  if not mv or agora - mv.t > 3000 or agora < mv.t then
    RV.mv[id] = { x = e.x, y = e.y, t = agora, vx = 0, vy = 0 }
    return e.x, e.y
  end
  if agora - mv.t >= 150 then
    local dt = agora - mv.t
    local ivx, ivy = (e.x - mv.x) / dt, (e.y - mv.y) / dt
    if ivx * ivx + ivy * ivy > 0.0001 then ivx, ivy = 0, 0 end    -- mais de 10 unidades/s: foi teleporte, nao andar
    mv.vx, mv.vy = mv.vx * 0.4 + ivx * 0.6, mv.vy * 0.4 + ivy * 0.6
    mv.x, mv.y, mv.t = e.x, e.y, agora
  end
  if relEstado ~= "andando" then return e.x, e.y end
  local sp2 = mv.vx * mv.vx + mv.vy * mv.vy
  if sp2 < 1e-8 then return e.x, e.y end                         -- (menos de 0,1 unidade/s: parado)
  if lx then
    local ax, ay = lx - e.x, ly - e.y
    if ax * ax + ay * ay < CO.COR_SALTO * CO.COR_SALTO then
      local adiante = (ax * mv.vx + ay * mv.vy) / sp2               -- ms que o grupo daqui esta a frente do dono
      if adiante < 0 then adiante = 0 elseif adiante > CO.LAT_MAX then adiante = CO.LAT_MAX end
      RV.lat = RV.lat * 0.97 + adiante * 0.03
      RV.latN = RV.latN + 1
    end
  end
  return e.x + mv.vx * RV.lat, e.y + mv.vy * RV.lat
end

function CO.contar(t)
  local n = 0
  for _ in pairs(t or {}) do n = n + 1 end
  return n
end

function CO.caca_texto()
  if repEraDono then return CO.cap_texto() end
  return (RV.cacaTxt or "") .. CO.cap_texto()
end

-- (dono) volta o grupo ao que fazia antes da perseguicao
function CO.caca_soltar(id, motivo)
  local s = CO.cacaDono[id]
  CO.cacaDono[id] = nil
  if not s then return end
  if CO.guD[id] then                                                -- v125
    CO.guD[id] = nil
    if CO.grupo_existe(id) then pcall(game.party_set_slot, id, CO.GU_SLOT, 0); pcall(game.party_set_slot, id, CO.VEL_SLOT or 906, 0) end
  end
  local Z = CO.congelados and CO.congelados[id]
  if Z then Z.b, Z.o, Z.x, Z.y = s.b, s.o, s.x, s.y; return end   -- parado por encontro: o descongelar devolve a IA de antes
  local okA, viva = pcall(game.party_is_active, id)
  if not (okA and viva == true) then return end
  if s.o and s.o >= 0 and not CO.grupo_existe(s.o) then s.b, s.o = 0, -1 end     -- v113: alvo antigo sumiu
  if s.b then pcall(game.party_set_ai_behavior, id, s.b) end
  if s.o and s.o >= 0 then pcall(game.party_set_ai_object, id, s.o) end
  if s.x then pcall(game.party_set_ai_target_position, id, game.pos.new({ o = vector3.new({ x = s.x, y = s.y, z = 0 }) })) end
  pcall(game.party_set_ai_initiative, id, (s.ini and s.ini > 0) and s.ini or 100)
  CO.ordem_conferir(id, true)                                    -- v135
  log(string.format("replica: grupo %d parou de perseguir o outro jogador (%s); volta ao que fazia", id, motivo or "fim"))
end

function CO.caca_dono_tick(agora)
  if next(CO.cacaDono) == nil then return end
  local fim = {}
  for id, C in pairs(CO.cacaDono) do
    if C.fim or agora - C.t > CO.CACA_VALE or not repEraDono or not ghost then fim[#fim + 1] = id end
  end
  for _, id in ipairs(fim) do CO.caca_soltar(id, CO.cacaDono[id].fim and "aviso" or "sem aviso") end
end

-- (dono) lista que chegou no batimento do outro PC
function CO.caca_receber(txt, agora)
  if not (repEraDono and ghost) then CO.caca_dono_tick(agora); return end
  for sid, sh in (txt or ""):gmatch("(%d+):(%d+)") do
    local id, h = tonumber(sid), tonumber(sh)
    local C = CO.cacaDono[id]
    if C then
      C.t = agora
    elseif not (CO.congelados and CO.congelados[id]) and id ~= ghost then
      local okA, viva = pcall(game.party_is_active, id)
      if okA and viva == true and pcall(game.str_store_party_name, 5, id) and CO.ident(id) == h then
        C = { t = agora }
        local okB, b = pcall(game.get_party_ai_behavior, 0, id)
        C.b = okB and tonumber(b) or nil
        local okO, o = pcall(game.get_party_ai_object, 0, id)
        C.o = okO and tonumber(o) or nil
        if pcall(game.party_get_ai_target_position, 0, id) then C.x, C.y = game.pos0.o.x, game.pos0.o.y end
        local okI, ini = pcall(game.party_get_ai_initiative, 0, id)
        C.ini = okI and tonumber(ini) or nil
        CO.cacaDono[id] = C
        log(string.format("replica: o outro jogador avisou que o grupo %d (%s) o persegue; aqui ele passa a seguir o fantasma", id, tostring(game.s5)))
      end
    end
    if C and not CO.guD[id] then
      -- v111: SEGUIR (travel_to_party), nunca atacar: atacar o fantasma virava batalha no mapa daqui
      local okB, b = pcall(game.get_party_ai_behavior, 0, id)
      local okO, o = pcall(game.get_party_ai_object, 0, id)
      if not (okB and b == 1 and okO and o == ghost) then         -- (so reaplica se a IA do modulo mudou: nao reinicia o caminho)
        pcall(game.party_set_ai_behavior, id, 1)
        pcall(game.party_set_ai_object, id, ghost)
        pcall(game.party_set_ai_initiative, id, 0)
      end
    end
  end
  for _, C in pairs(CO.cacaDono) do
    if not C.fim and C.t ~= agora then C.fim = true end
  end
  CO.caca_dono_tick(agora)
end

-- v113: antes de QUALQUER grupo sair do mundo (fantasma no salvamento, fantasmas antigos, grupo destruido no dono,
-- derrotado na batalha conjunta): devolve a IA dos grupos que perseguem o fantasma por aviso e tira o alvo de
-- qualquer outro grupo (inclusive o meu) cuja IA aponte para ele. Grupo indo ate um grupo removido derruba o jogo.
function CO.grupo_existe(o)
  local ok, viva = pcall(game.party_is_active, o)
  return ok and viva == true
end

function CO.soltar_do_fantasma(g)
  if g == ghost then
    for id in pairs(CO.cacaDono) do CO.caca_soltar(id, "salvamento") end
    CO.guia_soltar_todas()                                    -- v125: nenhum grupo vai para o save com ordem provisoria
  end
  for _, Z in pairs(CO.congelados or {}) do                      -- IA guardada para devolver depois tambem nao aponta
    if Z.o == g then Z.b, Z.o = 0, -1 end
  end
  -- v120g (teste 20/12, saque de vila): o grupo removido continuava na lista dos parados e CO.outro_tick mexia nele
  -- (SCRIPT ERROR: Invalid Party ID na tela)
  if CO.congelados then CO.congelados[g] = nil end
  local n = 0
  for id = 0, 3000 do
    if id ~= g then
      local okA, viva = pcall(game.party_is_active, id)
      if okA and viva == true then
        local okO, o = pcall(game.get_party_ai_object, 0, id)
        if okO and o == g then
          pcall(game.party_set_ai_behavior, id, 0)                   -- ai_bhvr_hold: o jogo escolhe outra coisa depois
          pcall(game.party_set_ai_object, id, -1)
          pcall(game.party_set_ai_initiative, id, 100)
          n = n + 1
        end
      end
    end
  end
  if n > 0 then log(string.format("remover grupo %d: %d grupo(s) com a IA apontando para ele foram soltos antes", g, n)) end
end
SOLTAR_DO_FANTASMA = CO.soltar_do_fantasma

-- v111: o fantasma so luta no mapa quando o outro jogador esta lutando de verdade (estado batalha, assalto de cerco,
-- bandidos da vila). Qualquer outra batalha com ele (um grupo da IA daqui que o atacou) e desfeita na hora: senao
-- aparecia "o outro jogador em batalha" sem ele estar em batalha nenhuma.
-- v119 (teste local): a batalha do fantasma no mapa e so a imagem da batalha do outro jogador, mas lordes daqui que
-- passavam perto entravam nela para ajudar (anexados ao fantasma): a caixa mostrava "pc2 + Conde Tribidan + Conde
-- Rimusk" e, quando o fantasma era recriado, eles ficavam presos numa batalha com um grupo que nao existe mais.
function CO.num(v) local n = tonumber(v); return n and math.floor(n) or nil end   -- v119e: co_num (local) so existe mais abaixo
-- Ninguem fica anexado ao fantasma (exceto o grupo dos bandidos da vila que o proprio coop poe)
function CO.fantasma_sem_ajudantes()
  if not ghost then return end
  local okN, n = pcall(game.party_get_num_attached_parties, 0, ghost)
  n = okN and CO.num(n) or 0
  for i = n - 1, 0, -1 do
    local okP, p = pcall(game.party_get_attached_party_with_rank, 0, ghost, i)
    p = okP and CO.num(p) or -1
    if p >= 0 and not (CO.outro and CO.outro.bandidos == p) then
      pcall(COOP_YAMA.sair, p)
      pcall(game.party_detach, p)
      CO.fsaT = CO.fsaT or {}
      CO.fsaT[p] = getTime()                             -- v132: a IA dele queria entrar nesta batalha (CO.conj_perto)
      CO.fsaLog = CO.fsaLog or {}
      if not CO.fsaLog[p] then
        CO.fsaLog[p] = true
        pcall(game.str_store_party_name, 5, p)
        log("fantasma: o grupo " .. p .. " (" .. tostring(game.s5) .. ") entrou na batalha do outro jogador aqui (so imagem): solto")
      end
    end
  end
end

function CO.fantasma_sem_batalha(agora)
  if not ghost or agora - (CO.fsbT or 0) < 500 then return end
  CO.fsbT = agora
  pcall(CO.fantasma_sem_ajudantes)
  local ok, op = pcall(game.party_get_battle_opponent, 0, ghost)
  op = ok and tonumber(op) or -1
  if op < 0 or op == game.const.p_main_party then return end
  local O = CO.outro
  if O and (O.luta or O.tipo == "batalha" or O.tipo == "bandidos" or (CO.TAREFA and CO.TAREFA[O.tipo]) or (O.tipo == "cerco" and O.b == 2)) then return end
  -- v118c (teste local): no PC2 isto rodava 2x por segundo, sempre com o grupo com que EU tinha acabado de me
  -- encontrar (agricultores 530, castelo Derchios 62, conde 593...): a batalha "voltava" logo depois de desfeita e o
  -- grupo era tirado da batalha DE VERDADE dele (agricultores x bandidos da tundra bugada; "em batalha de cerco" perto
  -- de castelo/lorde). Agora: o fantasma sai; o outro grupo so sai se a batalha for mesmo com o fantasma (ele tambem
  -- aponta para o fantasma) e nunca se for cidade/castelo/vila. Aviso no log: 1 vez a cada 30 s por grupo.
  -- v121: encerrar a batalha ja solta os DOIS lados; se ela nao for mesmo do fantasma, COOP_YAMA.sair nao mexe
  local okS, saiu = pcall(COOP_YAMA.sair, ghost)
  saiu = okS and saiu == true
  CO.fsbLog = CO.fsbLog or {}
  if agora - (CO.fsbLog[op] or -1e9) >= 30000 then
    CO.fsbLog[op] = agora
    log(string.format("fantasma: o jogo diz que o outro jogador esta em batalha com o grupo %d, mas ele nao esta lutando: " ..
      "%s", op, saiu and "batalha desfeita" or "marca velha, nao mexo"))
  end
end

function CO.patrulhar(id, x, y)
  pcall(game.party_set_ai_behavior, id, 2)                       -- ai_bhvr_patrol_location
  pcall(game.party_set_ai_target_position, id, game.pos.new({ o = vector3.new({ x = x, y = y, z = 0 }) }))
  pcall(game.party_set_ai_patrol_radius, id, 10)
end

-- bandido: dorme (hold) longe de todos os jogadores, acorda perto. O estado fica em slots do grupo (vai no save).
CO.DORMIR_BANDIDOS = false     -- v79: false = andam e atacam como no jogo base (so acorda os que estavam dormindo)
function CO.dormir(e)
  local id, SL = e.id, CO.SL
  local okAt, att = pcall(game.party_get_attached_to, 0, id)
  if okAt and type(att) == "number" and att > 0 then return end
  if not pcall(game.party_get_position, 0, id) then return end
  local x, y = game.pos0.o.x, game.pos0.o.y
  local d2 = math.huge
  for _, p in pairs(CO.jog) do
    local dx, dy = x - p[1], y - p[2]
    local d = dx * dx + dy * dy
    if d < d2 then d2 = d end
  end
  local okS, dorme = pcall(game.party_get_slot, 0, id, SL)
  dorme = okS and dorme == 1
  -- v79: DESLIGADO. Bandidos e desertores parados longe dos jogadores deixavam o mundo prospero demais (nao atacavam
  -- aldeoes nem caravanas). Agora andam como no jogo base; os que ja estavam dormindo no save acordam.
  if not dorme and CO.DORMIR_BANDIDOS and d2 > CO.R2 then
    local okB, b = pcall(game.get_party_ai_behavior, 0, id)
    local okO, o = pcall(game.get_party_ai_object, 0, id)
    local okI, ini = pcall(game.party_get_ai_initiative, 0, id)
    local tx, ty = x, y
    if pcall(game.party_get_ai_target_position, 0, id) then tx, ty = game.pos0.o.x, game.pos0.o.y end
    pcall(game.party_set_slot, id, SL + 1, (okB and type(b) == "number") and b or -1)
    pcall(game.party_set_slot, id, SL + 2, (okO and type(o) == "number") and o or -1)
    pcall(game.party_set_slot, id, SL + 3, math.floor(tx * 100 + 0.5))
    pcall(game.party_set_slot, id, SL + 4, math.floor(ty * 100 + 0.5))
    pcall(game.party_set_slot, id, SL + 5, (okI and type(ini) == "number") and ini or 100)
    pcall(game.party_set_slot, id, SL, 1)
    pcall(game.party_set_ai_behavior, id, 0)                     -- ai_bhvr_hold
    pcall(game.party_set_ai_initiative, id, 0)                   -- parado de verdade (nao sai correndo atras de ninguem)
    repStats.dorm = repStats.dorm + 1
  elseif dorme and (d2 < CO.R2ACORDA or not CO.DORMIR_BANDIDOS) then
    local _, b = pcall(game.party_get_slot, 0, id, SL + 1)
    local _, o = pcall(game.party_get_slot, 0, id, SL + 2)
    local _, tx = pcall(game.party_get_slot, 0, id, SL + 3)
    local _, ty = pcall(game.party_get_slot, 0, id, SL + 4)
    local _, ini = pcall(game.party_get_slot, 0, id, SL + 5)
    local feito = false
    if type(b) == "number" and CO.OBJ[b] and type(o) == "number" and o > 0 then
      local okA, ativo = pcall(game.party_is_active, o)
      if okA and ativo == true then
        pcall(game.party_set_ai_behavior, id, b)
        pcall(game.party_set_ai_object, id, o)
        feito = true
      end
    elseif b == 2 and type(tx) == "number" and type(ty) == "number" then
      CO.patrulhar(id, tx / 100, ty / 100)
      feito = true
    end
    -- hold, travel_to_point (resto das versoes antigas) ou desconhecido: patrulha em volta de onde esta
    if not feito then CO.patrulhar(id, x, y) end
    pcall(game.party_set_ai_initiative, id, (type(ini) == "number" and ini > 0) and ini or 100)
    pcall(game.party_set_slot, id, SL, 0)
    repStats.acord = repStats.acord + 1
  end
end

-- dono: caravana/aldeao parado no meio do mapa (hold ou travel_to_point) recebe de novo a viagem para uma cidade/vila
function CO.centro_ok(v, tipos)
  local maxFixa = rep_max_fixa()
  if type(v) ~= "number" or v <= 0 or not maxFixa or v > maxFixa then return false end
  local okA, ativo = pcall(game.party_is_active, v)
  if not (okA and ativo == true) then return false end
  local okT, t = pcall(game.party_get_slot, 0, v, 0)
  return okT and tipos[t] == true
end

function CO.reparar(e, agora)
  local id = e.id
  if (CO.rep[id] or 0) > agora then return end
  CO.rep[id] = agora + 30000                                     -- cada grupo e examinado no maximo a cada 30 s
  local okAt, att = pcall(game.party_get_attached_to, 0, id)
  if okAt and type(att) == "number" and att > 0 then return end  -- dentro de cidade/vila: o modulo cuida
  local okB, b = pcall(game.get_party_ai_behavior, 0, id)
  if not (okB and (b == 0 or b == 6)) then return end
  local tipos = (e.t == 11) and { [3] = true } or { [3] = true, [4] = true }   -- caravana: cidade; aldeao: cidade ou vila
  local alvo = nil
  for _, slot in ipairs({ 5, 126, 123 }) do                      -- ai_object, ultima cidade de comercio, casa
    local ok, v = pcall(game.party_get_slot, 0, id, slot)
    if ok and CO.centro_ok(v, tipos) then alvo = v; break end
  end
  if not alvo then return end
  pcall(game.party_set_ai_behavior, id, 1)                       -- ai_bhvr_travel_to_party
  pcall(game.party_set_ai_object, id, alvo)
  pcall(game.party_set_slot, id, 5, alvo)
  pcall(game.party_set_slot, id, 4, 13)                          -- spai_trading_with_town
  repStats.cons = repStats.cons + 1
end

-- um passo por tick: bandidos (os dois PCs) e conserto (so o dono)
function CO.passo(agora)
  local n = #repLista
  if n == 0 then return end
  if agora - CO.posT >= 500 then
    CO.posT = agora
    CO.jog = {}
    if pcall(game.party_get_position, 0, game.const.p_main_party) then CO.jog[1] = { game.pos0.o.x, game.pos0.o.y } end
    if ghost and atual then CO.jog[2] = { atual.x, atual.y } end
  end
  if CO.cur > n then CO.cur = 1 end
  local fim = math.min(CO.cur + 7, n)
  local band = CO.bandidos()
  for k = CO.cur, fim do
    local e = repLista[k]
    -- a lista so e revarrida a cada 5 s: grupo destruido nesse meio tempo da SCRIPT ERROR em qualquer outra operacao
    local okA, ativo = pcall(game.party_is_active, e.id)
    if not (okA and ativo == true) then
      -- nada
    elseif band[e.f] and e.t ~= 18 then                             -- (18 = covil: nao anda mesmo)
      CO.dormir(e)
    elseif repEraDono and (e.t == 11 or e.t == 15) then
      CO.reparar(e, agora)
    end
  end
  CO.cur = fim + 1
end

-- dono: guerra/paz entre os reinos + dono e faccao de cada centro
function CO.estado_texto()
  local c = game.const
  if not CO.reinos then
    CO.reinos = {}
    for _, nome in ipairs({ "fac_player_supporters_faction", "fac_kingdom_1", "fac_kingdom_2", "fac_kingdom_3",
                            "fac_kingdom_4", "fac_kingdom_5", "fac_kingdom_6", "fac_coop_outro_reino" }) do
      if c[nome] then CO.reinos[#CO.reinos + 1] = c[nome] end
    end
  end
  local K, R = CO.reinos, {}
  for i = 1, #K do
    for j = i + 1, #K do
      local ok, v = pcall(game.store_relation, 0, K[i], K[j])
      if ok and type(v) == "number" then R[#R + 1] = K[i] .. "," .. K[j] .. "," .. v end
    end
  end
  local C = {}
  if c.p_town_1 and c.p_salt_mine then
    for id = c.p_town_1, c.p_salt_mine - 1 do                    -- centers_begin .. centers_end
      local okL, lorde = pcall(game.party_get_slot, 0, id, 7)    -- slot_town_lord
      local okF, fac = pcall(game.store_faction_of_party, 0, id)
      if okL and okF and type(lorde) == "number" and type(fac) == "number" then C[#C + 1] = id .. "," .. lorde .. "," .. fac end
    end
  end
  return "R" .. table.concat(R, ";") .. "/C" .. table.concat(C, ";") .. "/V" .. CO.vilas_texto()
end

-- ---------------------------------------------------------------------------------
-- v116: ESTADO DAS VILAS nos dois PCs (no teste uma vila saqueada no PC2 continuava normal no PC1). Por vila:
-- id:estado:progresso:fumaca:icone (slots 35/36/38 e o icone do mapa). Vai no snapshot completo do dono do mundo
-- (saques da IA) e, a vila que EU estou saqueando, no batimento (|vr|), para o outro ver na hora. Quem recebe nunca
-- mexe na vila que ele mesmo esta saqueando.
-- ---------------------------------------------------------------------------------
function CO.vila_ler(v)
  local function s(n) local ok, x = pcall(game.party_get_slot, 0, v, n); return ok and tonumber(x) or 0 end
  local okI, ic = pcall(game.party_get_icon, 0, v)
  return s(35), s(36), s(38), okI and tonumber(ic) or -1, s(34)
end

function CO.vilas_texto()
  local c = game.const
  if not (c.p_village_1 and c.p_salt_mine) then return "" end
  local L = {}
  for v = c.p_village_1, c.p_salt_mine - 1 do
    local st, pr, fu, ic = CO.vila_ler(v)
    L[#L + 1] = v .. ":" .. st .. ":" .. pr .. ":" .. fu .. ":" .. ic
  end
  return table.concat(L, ";")
end

-- a vila que eu estou saqueando agora (ou acabei de saquear): "id:estado:progresso:fumaca:icone"
function CO.vila_minha_texto()
  local c = game.const
  local mp = c.p_main_party
  local agora = getTime()
  if not (c.p_village_1 and c.p_salt_mine) then return "" end
  local V = CO.vilaMinha
  if V and agora - V.t > 30000 then CO.vilaMinha, V = nil, nil end
  if not V or agora - (V.lidoT or 0) > 2000 then
    -- procura de novo a cada 2 s (sao ~110 vilas: barato)
    local achou
    for v = c.p_village_1, c.p_salt_mine - 1 do
      local st, _, _, _, por = CO.vila_ler(v)
      if st == 1 and por == mp then achou = v; break end
    end
    if achou then CO.vilaMinha = { v = achou, t = agora, lidoT = agora }
    elseif V then V.lidoT = agora end                  -- acabou: continua mandando o estado final por 30 s
    V = CO.vilaMinha
  end
  if not V then return "" end
  local st, pr, fu, ic = CO.vila_ler(V.v)
  return V.v .. ":" .. st .. ":" .. pr .. ":" .. fu .. ":" .. ic
end

-- aplica numa vila o estado que veio do outro PC. deOutro = a vila que o OUTRO JOGADOR esta saqueando
function CO.vila_aplicar(v, st, pr, fu, ic, deOutro)
  local c = game.const
  local mp = c.p_main_party
  local st0, pr0, fu0, ic0, por0 = CO.vila_ler(v)
  if st0 == 1 and por0 == mp then return false end     -- eu estou saqueando esta: o meu jogo manda
  local mudou = false
  if st ~= st0 then
    local sc = CO.script("script_village_set_state")
    if not (sc and pcall(game.call_script, sc, v, st)) then pcall(game.party_set_slot, v, 35, st) end
    mudou = true
  end
  if st == 1 then
    -- quem saqueia: o grupo do outro jogador (o jogo base so continua o saque com o saqueador perto; slot 908 =
    -- marca do grupo dele: aqui o saque nao anda sozinho, quem manda e o PC dele)
    local por = (deOutro and ghost) or por0
    if por and por >= 0 then pcall(game.party_set_slot, v, 34, por) end
    if deOutro and pr > 99 then pr = 99 end              -- quem fecha o saque dele e o PC dele (estado 2 vem depois)
  end
  if pr ~= pr0 then pcall(game.party_set_slot, v, 36, pr) end
  if fu ~= fu0 then
    if fu >= 1 then
      local p1 = CO.id("ID_particle_systems.py", "psys_map_village_fire")
      local p2 = CO.id("ID_particle_systems.py", "psys_map_village_fire_smoke")
      if p1 then pcall(game.party_add_particle_system, v, p1) end
      if p2 then pcall(game.party_add_particle_system, v, p2) end
    else
      pcall(game.party_clear_particle_systems, v)
    end
    pcall(game.party_set_slot, v, 38, fu)
    mudou = true
  end
  if ic >= 0 and ic ~= ic0 then pcall(game.party_set_icon, v, ic); mudou = true end
  return mudou
end

-- receptor do snapshot completo: todas as vilas (menos a que o outro jogador esta saqueando, que vem pelo |vr|)
function CO.vilas_aplicar(txt)
  local n = 0
  for sv, sst, spr, sfu, sic in tostring(txt or ""):gmatch("(%d+):(%-?%d+):(%-?%d+):(%-?%d+):(%-?%d+)") do
    local v = tonumber(sv)
    if not (CO.vilaOutro and CO.vilaOutro.v == v) then
      if CO.vila_aplicar(v, tonumber(sst), tonumber(spr), tonumber(sfu), tonumber(sic), false) then n = n + 1 end
    end
  end
  if n > 0 then log("estado: " .. n .. " vila(s) acertada(s) como no dono do mundo") end
end

-- |vr| do batimento do outro jogador: a vila que ele esta saqueando
function CO.vila_outro_receber(txt)
  local sv, sst, spr, sfu, sic = tostring(txt or ""):match("^(%d+):(%-?%d+):(%-?%d+):(%-?%d+):(%-?%d+)$")
  if not sv then
    -- v116b: ele parou de mandar a vila: se aqui ela ainda esta "sendo saqueada" pelo grupo dele, nao fica um saque
    -- fantasma (a vila volta ao normal; se ele continuar, o proximo |vr| marca de novo)
    local O = CO.vilaOutro
    CO.vilaOutro = nil
    if O and O.st == 1 then
      local st, _, _, _, por = CO.vila_ler(O.v)
      if st == 1 and por ~= game.const.p_main_party then
        CO.vila_aplicar(O.v, 0, 0, 0, -1, false)
        log("vila: " .. O.v .. " voltou ao normal (o outro jogador parou de saquear)")
      end
    end
    return
  end
  local v, st = tonumber(sv), tonumber(sst)
  local antes = CO.vilaOutro and CO.vilaOutro.st
  CO.vilaOutro = { v = v, st = st }
  if CO.vila_aplicar(v, st, tonumber(spr), tonumber(sfu), tonumber(sic), true) and antes ~= st then
    game.str_store_party_name(5, v)
    log("vila: " .. tostring(game.s5) .. " agora esta " .. (({ [0] = "normal", [1] = "sendo saqueada", [2] = "saqueada" })[st] or tostring(st)) ..
        " (saque de " .. tostring(ghostNome or "?") .. ")")
  end
end

-- receptor: aplica o estado do dono
function CO.aplicar_estado(txt)
  local rtxt, ctxt, vtxt = txt:match("^R(.-)/C(.-)/V(.*)$")   -- v116: + vilas
  if not rtxt then rtxt, ctxt = txt:match("^R(.-)/C(.*)$") end
  if not rtxt then return end
  if vtxt then
    local okV, errV = pcall(CO.vilas_aplicar, vtxt)
    if not okV then aviso_unico("vilas", "estado: erro ao aplicar as vilas: " .. tostring(errV)) end
  end
  local c = game.const
  local sup = c.fac_player_supporters_faction
  local outroF = c.fac_coop_outro_reino or -99
  for sa, sb, sv in rtxt:gmatch("(%d+),(%d+),(%-?%d+)") do
    -- v47: o dono escreve nos termos dele: o reino dele e o meu "outro" e vice-versa
    local a, b, v = CO.tf(tonumber(sa)), CO.tf(tonumber(sb)), tonumber(sv)
    local ok, l = pcall(game.store_relation, 0, a, b)
    if CO.extra_ignora(tonumber(sa), sup, outroF) or CO.extra_ignora(tonumber(sb), sup, outroF) or a == b then ok = false end
    if ok and type(l) == "number" and l ~= v then
      if (v < 0) ~= (l < 0) and a ~= sup and b ~= sup and a ~= outroF and b ~= outroF then
        -- mudou guerra <-> paz no dono: roda o script do modulo (mensagens, tregua, cercos, missoes)
        local sc = CO.script((v < 0) and "script_diplomacy_start_war_between_kingdoms" or "script_diplomacy_start_peace_between_kingdoms")
        local feito = sc ~= nil and pcall(game.call_script, sc, a, b, 1)
        game.str_store_faction_name(5, a)
        local na = game.s5
        game.str_store_faction_name(5, b)
        log(string.format("estado: %s e %s agora em %s (como no dono)%s", tostring(na), tostring(game.s5),
            (v < 0) and "GUERRA" or "PAZ", feito and "" or " [sem script do modulo: so a relacao]"))
        repStats.dipl = repStats.dipl + 1
      end
      pcall(game.set_relation, a, b, v)
    end
  end
  local jogador = c.trp_player or 0
  local sLorde, sFac = CO.script("script_give_center_to_lord"), CO.script("script_give_center_to_faction")
  local feitos = 0
  for sid, sl, sf in ctxt:gmatch("(%d+),(%-?%d+),(%-?%d+)") do
    if feitos >= 4 then break end                                -- no maximo 4 por snapshot (cada script e pesado)
    local id, lorde, fac = tonumber(sid), CO.tt(tonumber(sl)), CO.tf(tonumber(sf))
    local okL, ll = pcall(game.party_get_slot, 0, id, 7)
    local okF, lf = pcall(game.store_faction_of_party, 0, id)
    -- v47: feudo que o dono diz ser de um JOGADOR vem pelo resumo de reino de cada um (|rk|), nao daqui.
    -- Perda de feudo de jogador para a IA vale (o dono simulou), menos feudo meu tomado ha menos de 30 s.
    local outroT = c.trp_coop_outro_jogador or -99
    local deJogador = (lorde == jogador or lorde == outroT)
    local meuRecente = (ll == jogador and (CO.ganhoT[id] or -1e9) > getTime() - 30000) or
                       (CO.vasTomei[id] ~= nil and CO.vasTomei[id].ate > getTime() + 30000) or   -- v122: tomado por um de nos
                       (CO.vas.trai ~= nil and CO.vas.trai[id])                                   -- v125
    if okL and okF and not deJogador and not meuRecente and ((lorde >= 0 and ll ~= lorde) or lf ~= fac) then
      local chave = id .. ":" .. lorde .. ":" .. fac
      local tent = CO.tent[chave] or 0
      if tent < 2 then                                           -- se nao pegou em 2 tentativas, desiste (evita vai-e-volta)
        CO.tent[chave] = tent + 1
        feitos = feitos + 1
        if lorde >= 0 and ll ~= lorde then
          if not (sLorde and pcall(game.call_script, sLorde, id, lorde, 0)) then pcall(game.party_set_slot, id, 7, lorde) end
        elseif sFac then
          pcall(game.call_script, sFac, id, fac)
        end
        local okF2, lf2 = pcall(game.store_faction_of_party, 0, id)
        if okF2 and lf2 ~= fac then pcall(game.party_set_faction, id, fac) end
        CO.centro_mudou(id, lf)                                    -- v133
        game.str_store_party_name(5, id)
        log(string.format("estado: %s agora e do lorde %d / faccao %d (como no dono; aqui era %d / %d)", tostring(game.s5), lorde, fac, ll, lf))
        repStats.feudo = repStats.feudo + 1
      end
    end
  end
end

-- varredura incremental dos grupos ativos (so quem e autoridade precisa da lista)
local function rep_varrer_passo(agora)
  if not constantes_ok() then return end
  if not repScan then
    if agora < repProxScan then return end
    repScan = { prox = (rep_max_fixa() or 0) + 1, nova = {} }
  end
  -- v123: varre ate um pouco depois do maior numero visto (uma volta inteira a cada 10), para poder varrer mais vezes
  if not repScan.lim then
    CO.scanN = (CO.scanN or 0) + 1
    repScan.lim = (CO.scanN % 10 == 1 or not CO.scanMax) and REP_MAXID or math.min(REP_MAXID, CO.scanMax + 200)
  end
  local fim = math.min(repScan.prox + REP_PASSO - 1, repScan.lim)
  local principal = game.const.p_main_party
  for id = repScan.prox, fim do
    if id ~= ghost and id ~= principal then
      local ok, ativo = pcall(game.party_is_active, id)
      if ok and ativo == true then
        game.str_store_party_name(5, id)
        local nome = game.s5
        if type(nome) == "string" and not NOMES_FANTASMA[nome] then
          local okT, tipo = pcall(game.party_get_slot, 0, id, 0)         -- slot_party_type (module_constants.py)
          local okF, fac = pcall(game.store_faction_of_party, 0, id)
          -- v121: gado fora da replica: as manadas so existem no PC de quem as tem e os numeros nao batem (COOP_GADO)
          local okIm, im = pcall(game.party_get_slot, 0, id, 909)             -- v123: imagem (bandidos da vila): so existe aqui
          if not (okIm and im == 7348) and not COOP_GADO.anotar(repScan, id, okT and tipo or -1) then
          repScan.nova[#repScan.nova + 1] = { id = id, h = CO.ident(id), t = (okT and type(tipo) == "number") and tipo or -1,
                                              f = (okF and type(fac) == "number") and fac or -1 }
          end
        end
      end
    end
  end
  repScan.prox = fim + 1
  if repScan.prox > repScan.lim then
    CO.scanMax = 0
    for _, e in ipairs(repScan.nova) do if e.id > CO.scanMax then CO.scanMax = e.id end end
    if ghost and ghost > CO.scanMax then CO.scanMax = ghost end
    if repEraDono and repListaOk then
      local velhos = {}
      for _, e in ipairs(repLista) do velhos[e.id] = true end
      for _, e in ipairs(repScan.nova) do                    -- nasceu um grupo: a descricao ja vai junto
        if not velhos[e.id] and e.id ~= ghost then
          repKForcado = true
          local E = CO.E
          if not E.ped[e.id] and #E.pedQ < 120 then E.ped[e.id] = true; E.pedQ[#E.pedQ + 1] = e.id end
        end
      end
    end
    -- quem estava na lista antiga e nao esta na nova morreu (ou sumiu): avisa o outro PC para remover tambem
    local novos = {}
    for _, e in ipairs(repScan.nova) do novos[e.id] = true end
    if repEraDono then                    -- (a lista tambem e varrida no PC que so recebe, para os bandidos parados)
      for _, e in ipairs(repLista) do
        if not novos[e.id] then rep_registrar_morto(e.id, e.h, agora) end
      end
    end
    repLista = repScan.nova
    COOP_GADO.ids = repScan.gado or {}
    repScan = nil
    repListaOk = true
    repProxScan = agora + REP_REVARRER
  end
end

-- monta o snapshot aos poucos (REP_FATIA_MONTAR grupos por tick) e grava no fim
local function rep_mont_iniciar(agora, papel)
  if repMont then return end
  if agora - repUltEnvio < REP_ENVIO then return end
  repUltEnvio = agora
  local key = (agora - repUltKey) >= REP_KEYFRAME or repKForcado
  repKForcado = false
  if key then repUltKey = agora end
  repMont = { t0 = agora, lista = repLista, idx = 1, partes = {}, vivos = {}, key = key, papel = papel, ok = repListaOk }
  if key then
    local okE, est = pcall(CO.estado_texto)
    if okE then repMont.estado = est end
  end
end

local function rep_mont_passo(agora)
  local M = repMont
  if not M then return end
  local lista, partes, vivos = M.lista, M.partes, M.vivos
  local fim = math.min(M.idx + REP_FATIA_MONTAR - 1, #lista)
  for k = M.idx, fim do
    local e = lista[k]
    -- party_is_active nao gera erro em grupo destruido; party_get_position gera (SCRIPT ERROR na tela)
    local okA, ativo = pcall(game.party_is_active, e.id)
    if okA and ativo == true then
      vivos[#vivos + 1] = e
      local ok = pcall(game.party_get_position, 0, e.id)
      if ok then
        local p = game.pos0
        local qx = math.floor(p.o.x * 100 + 0.5)
        local qy = math.floor(p.o.y * 100 + 0.5)
        local okAt, att = pcall(game.party_get_attached_to, 0, e.id)
        local a = 0
        if okAt and type(att) == "number" and att > 0 then a = att end
        if a == 0 then CO.prx_anotar(M, e.id, p.o.x, p.o.y) end          -- v125
        -- a IA muda pouco: relida no maximo 1 vez por segundo por grupo (e sempre no snapshot completo)
        local c = CO.iac[e.id]
        if M.key or not c or agora - c.t >= 1000 then
          local b, o, tx, ty, s, so = CO.ler_ia(e.id)
          c = { t = agora, txt = b .. ":" .. o .. ":" .. tx .. ":" .. ty .. ":" .. s .. ":" .. so }
          CO.iac[e.id] = c
        end
        if e.t == 13 and a == 0 then CO.vel_amostra(e.id, qx, qy) end   -- v43: mede a velocidade dos lordes
        local pc = qx .. "," .. qy .. ","
        local chave = pc .. a .. "," .. c.txt
        local antigo = repEnviado[e.id]
        if not antigo or antigo:sub(1, #pc) ~= pc then repTipoMov[e.t or -1] = (repTipoMov[e.t or -1] or 0) + 1 end
        if M.key or antigo ~= chave then
          partes[#partes + 1] = e.id .. ":" .. e.h .. ":" .. qx .. ":" .. qy .. ":" .. a .. ":" .. c.txt
          repEnviado[e.id] = chave
        end
      end
    else
      repEnviado[e.id] = nil
      rep_registrar_morto(e.id, e.h, agora)
    end
  end
  M.idx = fim + 1
  if M.idx <= #lista then return end
  -- terminou de ler a lista: tira os mortos dela (se ela nao foi trocada no meio) e grava o snapshot
  if #vivos ~= #lista and repLista == lista then repLista = vivos end
  repMont = nil
  CO.prxL = M.prx                                               -- v125: grupos perto do outro jogador
  local rm, restam = {}, {}
  for _, m in ipairs(repMortos) do
    if agora - m.t < 3000 then
      rm[#rm + 1] = m.id .. ":" .. m.h
      restam[#restam + 1] = m
    end
  end
  repMortos = restam
  local okX, extra = pcall(CO.esp_texto, M.key)                     -- v123: descricoes de grupos, batalhas, lordes
  if not okX then aviso_unico("espt", "mundo unico: erro ao descrever: " .. tostring(extra)); extra = "" end
  if #partes == 0 and #rm == 0 and not M.estado and extra == "" then return end
  repSeq = repSeq + 1
  local corpo = table.concat(partes, ";")
  if #rm > 0 then corpo = corpo .. "#" .. table.concat(rm, ",") end
  if M.estado then corpo = corpo .. "@" .. M.estado end
  corpo = corpo .. extra .. "~T" .. math.floor(M.t0 or agora)                       -- v125
  -- o "$" no fim marca a mensagem inteira: quem recebe ignora um arquivo lido pela metade
  escrever("coop_snap_out.txt", string.format("%d|%s|%s|%d|%d|%s$",
      repSeq, M.papel, M.key and (M.ok and "K" or "Q") or "D", repEpoca, #partes, corpo))
  repStats.env = repStats.env + #partes
  if M.key then repStats.key = repStats.key + 1 end
end

-- remove um grupo DINAMICO que o dono diz ter sido destruido. Retorna true se nao precisa mais tentar.
-- =================================================================================
-- v125: GUIA DOS GRUPOS PERTO DE MIM. Desde a v123 o relogio anda nos dois PCs e quem so recebe o mundo simulava os
-- grupos perto dele por conta propria (os bandidos sorteiam outro caminho; os grupos fogem/perseguem o jogador DESTE
-- PC): cada tela levava o grupo para um lado e a correcao (erro > 1) o arrastava em 0,3 s = "teleporte".
-- Agora o grupo perto de mim ANDA ate onde o dono diz que ele esta: ordem de ir ate um ponto logo a frente dele e a
-- velocidade do grupo (slot 906, a mesma do grupo que mostra o outro jogador) ajustada para chegar junto. Posicao na
-- marra so muito longe do certo. Quem reage a MIM (foge/persegue) continua com a IA daqui, e a posicao dele vai no
-- batimento (|cap|) para o dono guiar o grupo la do mesmo jeito.
-- Slots 920..924 do grupo: a ordem de verdade (comportamento+1, alvo+2, x, y, iniciativa+1): se o mundo for salvo com
-- um grupo guiado, CO.grupos_vigia devolve a ordem ao carregar.
-- =================================================================================
CO.GU_ENTRA2, CO.GU_SAI2 = 36 * 36, 40 * 40
CO.GU_SALTO = 6.0              -- erro acima disso, a vista: vai direto
CO.GU_LONGE2 = 14 * 14         -- mais longe que isso de mim ninguem ve: pode ir direto com erro pequeno
CO.GU_SLOT = 920
CO.guD = {}                    -- (dono) grupos que reagem ao outro jogador: posicao vem dele
CO.guS = { n = 0, soma = 0, maior = 0, saltos = 0, presos = 0, t = 0 }

function CO.guia_novo(id, h, x, y, ts)
  local okI, ini = pcall(game.party_get_ai_initiative, 0, id)
  return { h = h, x = x, y = y, ts = ts, vx = 0, vy = 0, prox = 0, ini = okI and CO.num(ini) or 100, mult = 0 }
end

-- a ordem de verdade fica guardada no proprio grupo
function CO.guia_guardar(id, g, b, o, tx, ty)
  local s = CO.GU_SLOT
  pcall(game.party_set_slot, id, s, (b or 0) + 1)
  pcall(game.party_set_slot, id, s + 1, (o or -1) + 2)
  pcall(game.party_set_slot, id, s + 2, math.floor((tx or 0) * 100 + 0.5))
  pcall(game.party_set_slot, id, s + 3, math.floor((ty or 0) * 100 + 0.5))
  pcall(game.party_set_slot, id, s + 4, (g.ini or 100) + 1)
end

-- v135: O MOVIMENTO DO LORDE TEM DE SER O DA ORDEM DELE (slots 4 e 5). A IA do modulo (script_recalculate_ais, a cada 6 h)
-- roda tambem no PC que so recebe: a ordem mudava enquanto o lorde estava guiado, parado ou perseguindo, e depois ele
-- recebia de volta o movimento da ordem ANTIGA. script_party_set_ai_state nao faz nada quando a ordem e a mesma: ele
-- ficava parado (o rei e 2 lordes na porta de Sargoth, 28/12) ou ia para o lugar antigo ate o reino mudar de ordem.
-- Os valores sao os de script_party_set_ai_state. true = estava errado; so conserta com aplicar
CO.ORDEM = { [7] = 1, [14] = 1, [11] = 10, [12] = 10, [10] = 4 }                       -- a ordem segue um grupo
CO.ORDEM_PT = { [1] = { [4] = true, [6] = true }, [4] = { [3] = true, [6] = true },     -- a ordem e em volta de um lugar
                [5] = { [2] = true, [6] = true }, [16] = { [6] = true } }
function CO.ordem_conferir(id, aplicar)
  if not id or id == ghost or not CO.grupo_existe(id) or CO.slot_g(id, 0) ~= 13 then return false end
  local okA, at = pcall(game.party_get_attached_to, 0, id)
  if (okA and CO.num(at) or -1) >= 0 or COOP_YAMA.oponente(id) >= 0 then return false end
  local st, o = CO.slot_g(id, 4), CO.slot_g(id, 5)
  local quer, pt = CO.ORDEM[st], CO.ORDEM_PT[st]
  if not (quer or pt) or o < 0 or o == id or not CO.grupo_existe(o) then return false end
  if (o == 0 or o == ghost) and quer ~= 10 then return false end  -- (0 = slot vazio; um jogador so e acompanhado, nunca atacado)
  local okB, b = pcall(game.get_party_ai_behavior, 0, id)
  b = okB and CO.num(b)
  if not b then return false end
  local okO, ob = pcall(game.get_party_ai_object, 0, id)
  ob = okO and CO.num(ob) or -1
  if not pcall(game.party_get_position, 0, o) then return false end
  local ox, oy = game.pos0.o.x, game.pos0.o.y
  local ponto = false
  if quer then
    if b == quer and ob == o then return false end
    if b == 0 and pcall(game.party_get_position, 0, id) and (game.pos0.o.x - ox) ^ 2 + (game.pos0.o.y - oy) ^ 2 < 0.25 then
      return false                                               -- na porta de um lugar que ficou inimigo: o modulo o para
    end
  else
    if not CO.eh_centro(o) or (st == 1 and b == 0) then return false end
    if pt[b] and CO.PONTO[b] then
      if not pcall(game.party_get_ai_target_position, 0, id) then return false end
      if (game.pos0.o.x - ox) ^ 2 + (game.pos0.o.y - oy) ^ 2 <= 16 then return false end       -- o modulo sorteia a ate 2
      quer = b
    elseif pt[b] then
      if ob == o then return false end
      quer = b
    else
      quer = (st == 4 and CO.slot_g(id, 8) == 1) and 3 or 6
    end
    ponto = CO.PONTO[quer]
  end
  if not aplicar then return true end
  pcall(game.party_set_ai_behavior, id, quer)
  if ponto then pcall(game.party_set_ai_target_position, id, game.pos.new({ o = vector3.new({ x = ox, y = oy, z = 0 }) })) end
  pcall(game.party_set_ai_object, id, o)
  local okI, ini = pcall(game.party_get_ai_initiative, 0, id)
  if okI and CO.num(ini) == 0 then pcall(game.party_set_ai_initiative, id, st == 11 and 10 or 100) end
  return true
end

-- (dono do mundo) lorde que ja estava assim, neste mundo ou no save: errado em 2 passadas seguidas = conserta
CO.ordV = {}
function CO.ordem_vigia(id, agora)
  if RV.gu[id] or CO.guD[id] or CO.cacaDono[id] or CO.congelados[id] or CO.outro or CO.batalha or CO.conjTrava or
     CO.slot_g(game.const.p_main_party or 0, 917) == 1 or not CO.ordem_conferir(id) then
    CO.ordV[id] = nil
    return
  end
  local t = CO.ordV[id]
  if not t then CO.ordV[id] = agora; return end
  if agora - t < 3000 then return end
  CO.ordV[id] = nil
  if CO.ordem_conferir(id, true) then
    CO.ordN = (CO.ordN or 0) + 1
    if CO.ordN <= 30 then
      log(string.format("mapa: %s (grupo %d) estava com o movimento de uma ordem antiga; volta a cumprir a ordem %d, alvo %d",
        CO.vig_nome(id), id, CO.slot_g(id, 4), CO.slot_g(id, 5)))
    end
  end
end

-- fim da guia (ou grupo guiado que veio num save): devolve a ordem, a iniciativa e a velocidade normal
function CO.guia_devolver(id)
  if not CO.grupo_existe(id) then return false end
  local s = CO.GU_SLOT
  local b1 = CO.slot_g(id, s)
  if b1 <= 0 then return false end
  local b, o, ini = b1 - 1, CO.slot_g(id, s + 1) - 2, CO.slot_g(id, s + 4) - 1
  local x, y = CO.slot_g(id, s + 2) / 100, CO.slot_g(id, s + 3) / 100
  pcall(game.party_set_slot, id, s, 0)
  pcall(game.party_set_slot, id, CO.VEL_SLOT or 906, 0)
  if CO.OBJ[b] then
    if o >= 0 and CO.grupo_existe(o) then
      pcall(game.party_set_ai_behavior, id, b)
      pcall(game.party_set_ai_object, id, o)
    elseif pcall(game.party_get_position, 0, id) then
      if CO.eh_bandido(id) then CO.patrulhar(id, game.pos0.o.x, game.pos0.o.y) else pcall(game.party_set_ai_behavior, id, 0) end
    end
  else
    pcall(game.party_set_ai_behavior, id, b)
    if CO.PONTO[b] then pcall(game.party_set_ai_target_position, id, game.pos.new({ o = vector3.new({ x = x, y = y, z = 0 }) })) end
  end
  pcall(game.party_set_ai_initiative, id, ini >= 0 and ini or 100)
  CO.ordem_conferir(id, true)                                    -- v135
  return true
end

function CO.guia_soltar(id)
  if not RV.gu[id] then return end
  RV.gu[id] = nil
  CO.guia_devolver(id)
  RV.ia[id], RV.cor[id] = nil, nil
end

function CO.guia_soltar_todas()
  local L = {}
  for id in pairs(RV.gu) do L[#L + 1] = id end
  for _, id in ipairs(L) do CO.guia_soltar(id) end
end

-- nova posicao conhecida (ts = relogio de quem mandou): velocidade do grupo em unidades por ms
function CO.guia_amostra(g, x, y, ts)
  local dt = ts - g.ts
  if dt < 100 then return end
  local vx, vy = (x - g.x) / dt, (y - g.y) / dt
  if dt > 4000 or vx * vx + vy * vy > 0.0004 then vx, vy, g.vx, g.vy = 0, 0, 0, 0 end      -- foi um salto, nao andar
  g.vx, g.vy = g.vx * 0.2 + vx * 0.8, g.vy * 0.2 + vy * 0.8
  if vx == 0 and vy == 0 then g.vx, g.vy = 0, 0 end
  g.x, g.y, g.ts = x, y, ts
end

-- quanto o relogio daqui esta adiante do dele, pela mensagem que veio mais rapido (tira o vai e vem da rede)
function CO.guia_relogio(ts, agora)
  local d = agora - ts
  if not RV.desv or d < RV.desv or d - RV.desv > 3000 then RV.desv = d else RV.desv = RV.desv + math.min(2, d - RV.desv) end
end

-- receptor: uma entrada de snapshot. true = o grupo e guiado (nada mais a fazer com a posicao dele)
function CO.guia_entrada(T, id, e)
  local g = RV.gu[id]
  local ts = T.ts
  if not ts or not T.meuX then if g then CO.guia_soltar(id) end; return false end
  local dx, dy = e.x - T.meuX, e.y - T.meuY
  local d2 = dx * dx + dy * dy
  -- em batalha, parado por um encontro, reagindo a mim ou me seguindo por ordem: nao e guiado
  local fora = d2 > (g and CO.GU_SAI2 or CO.GU_ENTRA2) or e.a > 0 or RV.caca[id] or RV.segue[id] or CO.congelados[id] or
               COOP_YAMA.oponente(id) > 0 or (g and g.h ~= e.h)
  if fora then
    if g then CO.guia_soltar(id) end
    return false
  end
  if not g then
    g = CO.guia_novo(id, e.h, e.x, e.y, ts)
    RV.gu[id], RV.cor[id] = g, nil
    if d2 > 400 then                                -- entrou na vista: comeca do lugar certo
      pcall(game.party_set_position, id, game.pos.new({ o = vector3.new({ x = e.x, y = e.y, z = 0 }) }))
    end
  elseif ts - (g.prxT or -1e9) > 700 then                    -- (a posicao do batimento e mais exata que a do snapshot)
    CO.guia_amostra(g, e.x, e.y, ts)
  end
  g.visto = T
  if g.iat ~= e.iat then
    g.iat = e.iat
    local o = CO.OBJ[e.b] and CO.alvo_local(e.o, T.principal) or -1
    CO.guia_guardar(id, g, e.b, o, e.tx, e.ty)
    CO.espelhar_slots(T, id, e)
  elseif T.cheio then CO.espelhar_slots(T, id, e) end            -- v135: a IA daqui pode ter trocado a ordem dele
  return true
end

-- fim do snapshot: quem nao veio nele nao se mexeu no dono
function CO.guia_fim(T)
  if not T.ts then return end
  for _, g in pairs(RV.gu) do
    if g.visto ~= T and T.ts - (g.prxT or -1e9) > 700 then CO.guia_amostra(g, g.x, g.y, T.ts) end
  end
end

function CO.guia_por(id, x, y) pcall(game.party_set_position, id, game.pos.new({ o = vector3.new({ x = x, y = y, z = 0 }) })) end

-- v126: O CAMINHO NA TELA E CALCULADO AQUI, quadro a quadro: anda na velocidade do dono e tira o erro aos poucos (nunca
-- para e corre). A ordem de andar so serve para a animacao e a direcao: o ponto fica sempre longe a frente (na v125 ele
-- ficava a ~0,35: o grupo chegava, parava e esperava o proximo = "anda rapido e para"). A velocidade do motor nao e mexida.
CO.GU_FRENTE = 4.0             -- distancia do ponto a frente do grupo
CO.GU_TAU = 700                -- em quanto tempo (ms) um erro some
-- v127 (medido no jogo): so a posicao a cada quadro = o motor anda em 4% dos quadros (desliza sem animacao); posicao +
-- comportamento + ponto a cada quadro = 90% (igual a um grupo solto). O ponto e o mesmo ate o grupo virar ou chegar perto
function CO.guia_andar(id, g)
  if g.ord ~= 6 or not g.tx then return end
  pcall(game.party_set_ai_behavior, id, 6)
  pcall(game.party_set_ai_target_position, id, game.pos.new({ o = vector3.new({ x = g.tx, y = g.ty, z = 0 }) }))
end

function CO.guia_passo(id, g, agora, meuX, meuY)
  if not CO.grupo_existe(id) then return false end
  if CO.congelados[id] or COOP_YAMA.oponente(id) > 0 or not pcall(game.party_get_position, 0, id) then
    g.sx = nil
    return true
  end
  local x, y = game.pos0.o.x, game.pos0.o.y
  local mx, my = x - meuX, y - meuY
  local dm2 = mx * mx + my * my
  local dt = agora - (g.ult or agora)
  if dt < 0 then dt = 0 elseif dt > 250 then dt = 250 end
  g.ult = agora
  -- anda enquanto o tempo do OUTRO PC anda (o meu relogio para um instante e outro para acompanhar o dele)
  local andando = peerEstado ~= "parado"
  local idade = agora - (RV.desv or 0) - g.ts + 60
  local maxI = andando and 900 or 300                         -- (parou la: a proxima posicao ja vem com velocidade 0)
  if idade < 0 then idade = 0 elseif idade > maxI then idade = maxI end
  local vx, vy = g.vx, g.vy
  local px, py = g.x + vx * idade, g.y + vy * idade           -- onde ele esta agora no dono
  local v = math.sqrt(vx * vx + vy * vy)                      -- unidades por ms
  local S = CO.guS
  if g.ord == 6 and g.sx and dt > 0 then                      -- so para o log: o motor andou com ele neste quadro?
    S.mot = (S.mot or 0) + 1
    if (x - g.sx) ^ 2 + (y - g.sy) ^ 2 < 1e-9 then S.motPar = (S.motPar or 0) + 1 end
  end
  local sx, sy = g.sx or x, g.sy or y
  local junto = dm2 < 0.64 and not CO.tempo_parado()                                    -- encostado em mim (encontro): o motor leva
  if junto then sx, sy = x, y end
  local ex, ey = px - sx, py - sy
  local erro = math.sqrt(ex * ex + ey * ey)
  S.n, S.soma = S.n + 1, S.soma + erro
  if erro > S.maior then S.maior = erro end
  if junto then
    g.sx, g.wx, g.wy = nil, vx, vy
  elseif erro > (dm2 > CO.GU_LONGE2 and 3 or CO.GU_SALTO) then
    if dm2 <= CO.GU_LONGE2 then S.saltos = S.saltos + 1 end
    CO.guia_por(id, px, py)
    g.sx, g.sy, g.wx, g.wy = px, py, vx, vy
  else
    -- velocidade na tela: a do dono + um pouco para tirar o erro, com limite e sem tranco
    local qx, qy = vx + ex / CO.GU_TAU, vy + ey / CO.GU_TAU
    if v > 0.0001 and qx * vx + qy * vy < 0.25 * v * v then
      qx, qy = qx * 0.2 + vx * 0.35, qy * 0.2 + vy * 0.35     -- esta a frente do lugar certo: vai mais devagar, nao volta
    end
    local q = math.sqrt(qx * qx + qy * qy)
    local lim = v * 1.35 + 0.00025 + (erro > 1.5 and (erro - 1.5) / 1500 or 0)
    if q > lim then qx, qy = qx / q * lim, qy / q * lim end
    local f = math.min(1, dt / 180)
    -- a direcao vira na hora (como no jogo); so a rapidez muda aos poucos
    q = math.sqrt(qx * qx + qy * qy)
    local w0 = math.sqrt((g.wx or vx) ^ 2 + (g.wy or vy) ^ 2)
    local w1 = w0 + (q - w0) * f
    local wx, wy = 0, 0
    if q > 1e-7 then wx, wy = qx / q * w1, qy / q * w1 end
    if v == 0 and erro < 0.03 then wx, wy = 0, 0 end
    g.wx, g.wy = wx, wy
    g.sx, g.sy = sx + wx * dt, sy + wy * dt
    if (g.sx - x) ^ 2 + (g.sy - y) ^ 2 > 1e-10 then CO.guia_por(id, g.sx, g.sy); CO.guia_andar(id, g) end
    if agora - (g.aguaT or 0) > 400 then                      -- a reta passou pelo mar: vai para o lugar certo
      g.aguaT = agora
      if CO.agua(id) then CO.guia_por(id, g.x, g.y); g.sx, g.sy = g.x, g.y end
    end
  end
  if agora < g.prox then return true end
  g.prox = agora + 100
  -- a iniciativa do jogo faria o grupo reagir a OUTROS grupos daqui: so vale para reagir a mim, de perto
  local ini = (dm2 < 81 and agora >= (g.semIni or 0)) and g.ini or 0
  if g.dono then ini = 0 end
  if ini > 0 and agora - (g.curT or 0) >= 200 then
    g.curT = agora
    local okB, cb = pcall(game.get_party_ai_current_behavior, 0, id)
    local okO, co = pcall(game.get_party_ai_current_object, 0, id)
    if okB and okO and g.ord and CO.num(cb) ~= g.ord and CO.num(co) ~= game.const.p_main_party then
      g.semIni, ini = agora + 4000, 0
    end
  end
  if ini ~= g.iniAg then g.iniAg = ini; pcall(game.party_set_ai_initiative, id, ini) end
  -- ordem para a animacao: andar para um ponto longe na direcao em que ele vai; parado la: parado aqui
  local wx, wy = g.wx or 0, g.wy or 0
  local w = math.sqrt(wx * wx + wy * wy)
  local ord = (w > (g.ord == 6 and 0.00006 or 0.00012)) and 6 or 0
  local okB, b = pcall(game.get_party_ai_behavior, 0, id)
  if g.ord ~= ord or not (okB and CO.num(b) == ord) then
    g.ord, g.tx = ord, nil
    pcall(game.party_set_ai_behavior, id, ord)
  end
  if ord == 6 then
    local bx, by = g.sx or x, g.sy or y
    local ux, uy = wx / w, wy / w
    local novo = g.tx == nil or agora - g.tt > 3000
    if not novo then
      local tx, ty = g.tx - bx, g.ty - by
      local d = math.sqrt(tx * tx + ty * ty)
      novo = d < CO.GU_FRENTE * 0.5 or (tx * ux + ty * uy) < d * 0.985      -- perto demais, ou virou mais de ~10 graus
    end
    if novo then
      g.tx, g.ty, g.tt = bx + ux * CO.GU_FRENTE, by + uy * CO.GU_FRENTE, agora
      pcall(game.party_set_ai_target_position, id, game.pos.new({ o = vector3.new({ x = g.tx, y = g.ty, z = 0 }) }))
    end
  end
  return true
end

function CO.guia_tick(L, agora)
  if next(L) == nil or not pcall(game.party_get_position, 0, game.const.p_main_party) then return end
  local mx, my = game.pos0.o.x, game.pos0.o.y
  local fim = {}
  for id, g in pairs(L) do
    if not CO.guia_passo(id, g, agora, mx, my) then fim[#fim + 1] = id end
  end
  for _, id in ipairs(fim) do L[id] = nil end
end

-- canal rapido (vai no batimento, a cada passada do mapa): "hora;id:x:y,id:x:y"
function CO.pos_texto(marca, L0, agora)
  local L = {}
  for _, id in ipairs(L0) do
    if #L >= 45 then break end
    if CO.grupo_existe(id) and pcall(game.party_get_position, 0, id) then
      L[#L + 1] = string.format("%d:%d:%d", id, math.floor(game.pos0.o.x * 100 + 0.5), math.floor(game.pos0.o.y * 100 + 0.5))
    end
  end
  return #L > 0 and (marca .. math.floor(agora) .. ";" .. table.concat(L, ",")) or ""
end

-- |prx| (dono): os grupos perto do outro jogador, para a tela dele. |cap| (receptor): os que reagem a mim
CO.prxN = 0
function CO.cap_texto()
  local agora, L = getTime(), {}
  if repEraDono then
    CO.prxN = 0
    if not CO.ghPos then return "" end
    for id, p in pairs(CO.prxL or {}) do
      if id ~= ghost and not CO.cacaDono[id] then L[#L + 1] = { id, p } end
    end
    table.sort(L, function(a, b) return a[2] < b[2] end)
    for i, v in ipairs(L) do L[i] = v[1] end
    CO.prxN = #L
    return CO.pos_texto("|prx|", L, agora)
  end
  for id in pairs(RV.caca) do L[#L + 1] = id end
  CO.prxN = #L
  return CO.pos_texto("|cap|", L, agora)
end

-- (dono, montando o snapshot) anota quem esta perto do outro jogador
function CO.prx_anotar(M, id, x, y)
  if not CO.ghPos then return end
  local d2 = (x - CO.ghPos.x) ^ 2 + (y - CO.ghPos.y) ^ 2
  if d2 < 26 * 26 then M.prx = M.prx or {}; M.prx[id] = d2 end
end

function CO.prx_receber(txt, agora)
  if not txt or repEraDono then return end
  local ts, corpo = txt:match("^(%-?%d+);(.*)$")
  ts = tonumber(ts)
  if not ts then return end
  CO.guia_relogio(ts, agora)
  for sid, sx, sy in corpo:gmatch("(%d+):(%-?%d+):(%-?%d+)") do
    local g = RV.gu[tonumber(sid)]
    if g then
      CO.guia_amostra(g, tonumber(sx) / 100, tonumber(sy) / 100, ts)
      g.prxT = ts
    end
  end
end

-- (dono) os grupos que reagem ao outro jogador andam aqui como na tela dele
function CO.cap_receber(txt, agora)
  if not txt or not repEraDono then return end
  local ts, corpo = txt:match("^(%-?%d+);(.*)$")
  ts = tonumber(ts)
  if not ts then return end
  CO.guia_relogio(ts, agora)
  for sid, sx, sy in corpo:gmatch("(%d+):(%-?%d+):(%-?%d+)") do
    local id, x, y = tonumber(sid), tonumber(sx) / 100, tonumber(sy) / 100
    local C = CO.cacaDono[id]
    if C and not C.fim and not CO.congelados[id] and CO.grupo_existe(id) then
      local g = CO.guD[id]
      if not g then
        g = CO.guia_novo(id, 0, x, y, ts)
        g.dono, g.ini = true, C.ini or 100
        CO.guD[id] = g
        CO.guia_guardar(id, g, C.b, C.o, C.x, C.y)
      else
        CO.guia_amostra(g, x, y, ts)
      end
    end
  end
end

function CO.guia_log()
  local S = CO.guS
  if S.n > 0 then
    log(string.format("fluidez: %d grupos guiados perto de mim (%d pela posicao do outro jogador) | distancia do lugar certo: media %.2f, maior %.2f | saltos a vista %d | motor parado em %d%% dos quadros",
      CO.contar(RV.gu), CO.contar(CO.guD), S.soma / S.n, S.maior, S.saltos, math.floor((S.motPar or 0) * 100 / math.max(1, S.mot or 0))))
  end
  CO.guS = { n = 0, soma = 0, maior = 0, saltos = 0, presos = 0 }
end

local function rep_remover_grupo(id, h, meuX, meuY, principal)
  local maxFixa = rep_max_fixa()
  if not (maxFixa and id > maxFixa and id ~= principal and id ~= ghost and not CO.XJ.eh(id)) then return true end
  local okA, ativo = pcall(game.party_is_active, id)
  if not (okA and ativo == true) then return true end
  game.str_store_party_name(5, id)
  local nome = game.s5
  if type(nome) ~= "string" or CO.ident(id) ~= h then return true end          -- outro grupo com esse id: nao e o mesmo
  local longe = true
  if meuX and pcall(game.party_get_position, 0, id) then
    local dx, dy = game.pos0.o.x - meuX, game.pos0.o.y - meuY
    longe = (dx * dx + dy * dy) >= (REP_RESPEITO * REP_RESPEITO)
  end
  if not longe and not CO.tempo_parado() then return false end                                            -- perto de mim: tenta de novo depois
  rep_migalha(string.format("remover grupo %d (destruido no dono)", id))
  RV.perto[id] = nil
  remover_seguro(id)
  repStats.rem = repStats.rem + 1
  return true
end

local function rep_assumir(agora, papel, motivo)
  repDono = papel
  repEpoca = repEpoca + 1
  CO.esp_ver_topo(); CO.E.topoA, CO.E.orf = CO.E.topo, nil        -- v124: ate que numero eu conhecia ao assumir
  repPedido = false
  repEnviado, repUltKey = {}, 0
  repStats.trocas = repStats.trocas + 1
  log(string.format("replica: assumi o ESTADO do mundo (epoca %d): %s", repEpoca, motivo))
end

-- aplica UMA entrada de snapshot (um grupo)
local function rep_entrada(T, e)
  local id = e.id
  T.visto[id] = e.h
  if T.meuX then
    local dx, dy = e.x - T.meuX, e.y - T.meuY
    local d2 = dx * dx + dy * dy
    if d2 < REP_ATENCAO2 and id ~= T.principal and id ~= ghost then
      local pv = RV.perto[id]
      if pv then pv.t, pv.h = T.agora, e.h else RV.perto[id] = { t = T.agora, h = e.h } end   -- se sumir daqui, fui eu
    end
    if d2 < CO.CACA_PERTO2 and id ~= T.principal and id ~= ghost then                       -- v109: vigia se me persegue
      local vz = RV.viz[id]
      if vz then vz.t, vz.h = T.agora, e.h else RV.viz[id] = { t = T.agora, h = e.h } end
    end
    if d2 < REP_RESPEITO2 and RV.gu[id] and RV.gu[id].h == e.h and T.ts then CO.guia_amostra(RV.gu[id], e.x, e.y, T.ts); RV.gu[id].visto = T end
    if d2 < REP_RESPEITO2 and not CO.tempo_parado() then repStats.perto = repStats.perto + 1; RV.cor[id] = nil; return end   -- encontro em andamento?
  end
  if id == T.principal or id == ghost or CO.XJ.eh(id) then return end
  RV.segue[id] = (e.o == -3 and not CO.sou_extra() and (e.b == 1 or e.b == 3 or e.b == 10)) or nil      -- v125: ordem de seguir a mim: anda com a IA daqui
  local okA, ativo = pcall(game.party_is_active, id)
  if not (okA and ativo == true) then return end
  game.str_store_party_name(5, id)
  local nome = game.s5
  if type(nome) ~= "string" or NOMES_FANTASMA[nome] or CO.ident(id) ~= e.h then
    repStats.nome = repStats.nome + 1
    return
  end
  if T.cheio then repComuns[id] = e.h end
  if CO.congelados[id] then return end                       -- v127: em encontro com um jogador: nada o tira do lugar
  local okAt, anexado = pcall(game.party_get_attached_to, 0, id)
  if not okAt or type(anexado) ~= "number" or anexado < 0 then anexado = 0 end
  if anexado == 0 and CO.guia_entrada(T, id, e) then return end                    -- v125
  if anexado > 0 and RV.gu[id] then CO.guia_soltar(id) end
  local maxFixa = rep_max_fixa()
  local aqui_centro = (anexado == 0) or (maxFixa ~= nil and anexado <= maxFixa)   -- aqui: solto ou dentro de cidade/castelo
  local la_centro = (e.a == 0) or (maxFixa ~= nil and e.a <= maxFixa)               -- la: idem
  if not (aqui_centro and la_centro) then
    -- membro de exercito (anexado a outro grupo) em um dos lados, ou limite desconhecido: nao mexe na estrutura
    repStats.pulo = repStats.pulo + 1
  elseif e.a > 0 then
    -- no dono o grupo esta dentro de uma cidade/castelo: faz o mesmo aqui
    if anexado ~= e.a then
      rep_migalha(string.format("anexar grupo %d ao centro %d (aqui anexado a %d)", id, e.a, anexado))
      if anexado > 0 then pcall(game.party_detach, id) end
      if CO.esp_anexar(id, e.a) then repStats.anex = repStats.anex + 1 end       -- v124: vai ate a cidade antes de entrar
    end
    CO.espelhar(T, id, e)
  else
    -- no dono o grupo esta solto no mapa: se aqui ele esta dentro de uma cidade, tira de la
    if anexado > 0 then
      rep_migalha(string.format("soltar grupo %d do centro %d", id, anexado))
      pcall(game.party_detach, id)
      repStats.solt = repStats.solt + 1
    end
    -- v40: posicao com correcao SUAVE. A posicao do dono chega atrasada (rede + fatias); teleportar o grupo para ela
    -- 4 vezes por segundo, enquanto a simulacao local (com a mesma IA) ja o anda para frente, dava o "tranco".
    -- Agora: erro pequeno com o relogio andando = ignorado; erro medio = corrigido aos poucos em CO.suavizar;
    -- erro grande, grupo longe de mim ou recem-saido de cidade = direto.
    local lx, ly = nil, nil
    if anexado == 0 and pcall(game.party_get_position, 0, id) then lx, ly = game.pos0.o.x, game.pos0.o.y end
    -- v110: a posicao do dono chega ATRASADA; com o relogio andando, o grupo aqui ja andou para frente e a correcao
    -- o puxava para tras (o tranco de quem anda). Agora a posicao do dono e projetada para frente pela velocidade do
    -- grupo (medida entre snapshots) vezes o atraso (calibrado sozinho). Tudo e comparado com essa posicao prevista.
    local px, py = CO.prever(T, id, e, lx, ly)
    local direto = (lx == nil)
    local dx, dy = 0, 0
    if not direto then
      dx, dy = px - lx, py - ly
      local err2 = dx * dx + dy * dy
      local mx, my = (T.meuX or e.x) - e.x, (T.meuY or e.y) - e.y
      local salto = (RV.caca[id] or RV.segue[id]) and CO.CACA_SALTO or CO.COR_SALTO      -- v109: me perseguindo = a IA daqui manda
      if (mx * mx + my * my) > CO.COR_VISTA2 then
        -- longe de mim (ninguem ve): v109 so corrige com erro acima de COR_PULO_ANDANDO (antes ia direto sempre:
        -- centenas de teleportes por segundo sem necessidade)
        RV.cor[id] = nil
        if err2 > CO.COR_PULO_ANDANDO * CO.COR_PULO_ANDANDO then direto = true; repStats.apL = (repStats.apL or 0) + 1 end
      elseif err2 > salto * salto then
        direto = true
        repStats.apS = (repStats.apS or 0) + 1
      elseif relEstado == "andando" then
        -- v41: relogio andando e grupo perto de mim: quem anda e a simulacao local (com a IA do dono), assim o
        -- grupo ANDA de verdade (animacao de caminhada). Erro pequeno fica com a simulacao local.
        -- v109: erro medio (acima de COR_PULO_ANDANDO) nao e mais um teleporte: e corrigido rapido (~0,3 s) em
        -- CO.suavizar, por cima do andar local; grupo me perseguindo fica so com a simulacao local.
        if err2 > CO.COR_PULO_ANDANDO * CO.COR_PULO_ANDANDO and not RV.caca[id] and not RV.segue[id] then
          RV.cor[id] = { dx = dx, dy = dy, h = e.h, rapido = true }
          repStats.rap = (repStats.rap or 0) + 1
        else
          RV.cor[id] = nil
          repStats.suave = repStats.suave + 1
        end
      else
        local minimo = (relEstado == "andando") and CO.COR_MIN_ANDANDO or CO.COR_MIN_PARADO
        if err2 < minimo * minimo then
          RV.cor[id] = nil                         -- ja esta (quase) onde o dono esta: deixa a simulacao local
        else
          RV.cor[id] = { dx = dx, dy = dy, h = e.h } -- o erro inteiro, a corrigir aos poucos
        end
        repStats.suave = repStats.suave + 1
      end
    end
    if direto then
      RV.cor[id] = nil
      game.party_set_position(id, game.pos.new({ o = vector3.new({ x = px, y = py, z = 0 }) }))
      repStats.ap = repStats.ap + 1
    end
    -- v39: em vez do "rumo" (ponto inventado logo a frente), a IA local recebe a MESMA ordem do dono
    -- (mesmo destino); assim o grupo anda de frente e, se este PC virar dono, segue a viagem de verdade
    CO.espelhar(T, id, e)
  end
end

-- (receptor) a cada tick, tira uma fracao do erro de posicao de cada grupo em correcao: parece movimento continuo
function CO.suavizar(agora)
  local dt = agora - CO.suT
  CO.suT = agora
  if next(RV.cor) == nil then return end
  local andando = (relEstado == "andando")           -- v41: relogio andando = a simulacao local anda os grupos
  if dt <= 0 then return end
  if dt > 500 then dt = 500 end                     -- voltou de menu/pausa longa: nada de salto acumulado
  -- v109: andando, so as correcoes "rapidas" (erro medio) continuam, num ritmo maior (~0,3 s), em vez de teleporte
  local f = math.min(1, dt / 1000 * (andando and CO.COR_RAPIDO or CO.COR_RAPIDEZ))
  local fim = {}
  for id, c in pairs(RV.cor) do
    local okA, ativo = pcall(game.party_is_active, id)
    if not (okA and ativo == true) or not pcall(game.party_get_position, 0, id) then
      fim[#fim + 1] = id
    elseif andando and not c.rapido then
      -- v119d: a correcao parava no meio do caminho (reta): perto da costa o grupo podia ficar NO MAR e nao andar
      -- mais. Parando na agua, vai direto ao ponto certo (que e terra: e onde o dono esta)
      if CO.agua(id) then
        game.party_set_position(id, game.pos.new({ o = vector3.new({ x = game.pos0.o.x + c.dx, y = game.pos0.o.y + c.dy, z = 0 }) }))
      end
      fim[#fim + 1] = id
    else
      local fx, fy = game.pos0.o.x + c.dx, game.pos0.o.y + c.dy
      local sx, sy = c.dx * f, c.dy * f
      local x, y = game.pos0.o.x + sx, game.pos0.o.y + sy
      game.party_set_position(id, game.pos.new({ o = vector3.new({ x = x, y = y, z = 0 }) }))
      c.dx, c.dy = c.dx - sx, c.dy - sy
      if CO.agua(id) then                                -- v119d: a reta passou pelo mar: vai direto
        game.party_set_position(id, game.pos.new({ o = vector3.new({ x = fx, y = fy, z = 0 }) }))
        c.dx, c.dy = 0, 0
      end
      if c.dx * c.dx + c.dy * c.dy < 0.0001 then fim[#fim + 1] = id end
    end
  end
  for _, id in ipairs(fim) do RV.cor[id] = nil end
end

-- fim do snapshot: remocao por lista completa, avisos de destruicao e (se eu pedi o mundo) assumir o estado
local function rep_tarefa_fim(T, agora)
  CO.guia_fim(T)                                              -- v125
  local principal, meuX, meuY = T.principal, T.meuX, T.meuY
  if T.tipo == "K" then
    local maxFixa = rep_max_fixa()
    if not maxFixa and not repAvisoRemocao then
      repAvisoRemocao = true
      log("replica: nao consegui descobrir os grupos predefinidos; remocao de grupos destruidos desligada")
    end
    local sumidos = {}
    for id, h in pairs(repComuns) do
      if T.visto[id] ~= h then sumidos[#sumidos + 1] = id end
    end
    for _, id in ipairs(sumidos) do                       -- (nao se mexe na tabela durante o pairs)
      if rep_remover_grupo(id, repComuns[id], meuX, meuY, principal) then repComuns[id] = nil end
    end
  end
  for sid, sh in T.rmstr:gmatch("(%d+):(%d+)") do          -- avisos de destruicao do dono
    local id = tonumber(sid)
    if rep_remover_grupo(id, tonumber(sh), meuX, meuY, principal) then repComuns[id] = nil end
  end
  if T.estado then                                           -- guerra/paz e feudos do dono
    local okE, errE = pcall(CO.aplicar_estado, T.estado)
    if not okE and not repErroLogado then
      repErroLogado = true
      log("replica: erro ao aplicar guerra/paz/feudos: " .. tostring(errE))
    end
  end
  if T.tipo == "K" then                                       -- v123: o que falta / sobra aqui em relacao ao dono
    local okC, errC = pcall(CO.esp_completo, T, agora)
    if not okC then aviso_unico("espc", "mundo unico: erro ao comparar: " .. tostring(errC)) end
  end
  local elegivel = (repPapel == "host" and autoridade == "host") or (repPapel == "join" and autoridade == "cliente")
  if T.cheio and repPedido and elegivel and CO.esp_pronto(agora) then
    rep_assumir(agora, repPapel, "recebi o mundo completo do dono anterior")
  end
end

-- um passo da aplicacao (chamado todo tick); tudo=true termina o snapshot de uma vez
local function rep_tarefa_passo(agora, tudo)
  local T = repTarefa
  if not T then return end
  if repDono == repPapel then repTarefa = nil; return end       -- virei dono no meio: descarta
  local n, acabou = 0, false
  while tudo or n < REP_FATIA_APLICAR do
    local item = T.it()
    if not item then acabou = true; break end
    -- id:hash:x:y:anexado:comportamento:objeto:alvoX:alvoY:ai_state:ai_object
    local sid, sh, sx, sy, sa, siat, sb, so, stx, sty, ss, sso =
      item:match("^(%d+):(%d+):(%-?%d+):(%-?%d+):(%d+):((%-?%d+):(%-?%d+):(%-?%d+):(%-?%d+):(%-?%d+):(%-?%d+))$")
    if sid then
      n = n + 1
      rep_entrada(T, { id = tonumber(sid), h = tonumber(sh), x = tonumber(sx) / 100, y = tonumber(sy) / 100, a = tonumber(sa),
                       b = tonumber(sb), o = tonumber(so), tx = tonumber(stx) / 100, ty = tonumber(sty) / 100,
                       s = tonumber(ss), so = tonumber(sso), iat = siat })
    end
  end
  if acabou then
    repTarefa = nil
    rep_tarefa_fim(T, agora)
  end
end

local function rep_aplicar(texto, agora, papel)
  -- formato (depois do contador do auxiliar):  seq|papel|K, Q ou D|epoca|n|id:hash:x:y:a;...#id:hash,id:hash
  local rseq, rpapel, tipo, repoca, resto = texto:match("^%d+|(%d+)|(%a+)|(%a)|(%d+)|%d+|(.*)$")
  if not rpapel then return end
  rseq, repoca = tonumber(rseq), tonumber(repoca)
  if tipo == "E" then
    -- aviso do OUTRO PC (que esta so recebendo): grupos que ele destruiu (ex.: bandidos derrotados por ele)
    if repDono == papel and rpapel ~= papel and repoca == repEpoca then
      local _, rmstr = resto:match("^(.-)#(.*)$")
      if rmstr then
        local principal = game.const.p_main_party
        local meuX, meuY = nil, nil
        if pcall(game.party_get_position, 0, principal) then meuX, meuY = game.pos0.o.x, game.pos0.o.y end
        for sid, sh in rmstr:gmatch("(%d+):(%d+)") do
          local id = tonumber(sid)
          repStats.evrec = repStats.evrec + 1
          if rep_remover_grupo(id, tonumber(sh), meuX, meuY, principal) then repComuns[id] = nil end
        end
      end
    end
    return
  end
  -- so aplica snapshot do DONO atual, na epoca atual (eu nao aplico o meu proprio nem o de quem perdeu o posto)
  if repDono == papel or rpapel ~= repDono or repoca ~= repEpoca then
    repStats.ign = repStats.ign + 1
    return
  end
  if repTarefa then rep_tarefa_passo(agora, true) end            -- termina o snapshot anterior antes de comecar outro
  local semX, extra = resto:match("^(.-)(~.*)$")                   -- v123: descricoes de grupos
  if semX then
    resto = semX
    local okX, errX = pcall(CO.esp_receber, extra, agora)
    if not okX then aviso_unico("espr", "mundo unico: erro ao receber: " .. tostring(errX)) end
  end
  local semEstado, estado = resto:match("^(.-)@(.*)$")             -- v39: estado (guerra/paz, feudos) depois do "@"
  if semEstado then resto = semEstado end
  local entradas, rmstr = resto:match("^(.-)#(.*)$")
  if not entradas then entradas, rmstr = resto, "" end
  local T = { entradas = {}, idx = 1, visto = {}, tipo = tipo, cheio = (tipo == "K" or tipo == "Q"),
              rmstr = rmstr, principal = game.const.p_main_party, agora = agora,
              ts = extra and tonumber(extra:match("~T(%-?%d+)")) or nil }                  -- v125: hora em que o dono leu as posicoes
  if T.ts then CO.guia_relogio(T.ts, agora) end
  if T.cheio then T.estado = estado end
  if pcall(game.party_get_position, 0, T.principal) then
    T.meuX, T.meuY = game.pos0.o.x, game.pos0.o.y
  end
  -- v110: as entradas sao lidas aos poucos (fatia a fatia, em rep_tarefa_passo): ler todas de uma vez travava um
  -- quadro a cada snapshot (~2,4 por segundo), o tranco ritmado do PC2
  T.it = entradas:gmatch("[^;]+")
  if T.cheio then
    repLacuna = 0
  elseif rseq ~= repVersaoAplicada + 1 then
    repLacuna = repLacuna + math.max(1, rseq - repVersaoAplicada - 1)      -- pulou snapshots
  end
  repVersaoAplicada = rseq
  repStats.rec = repStats.rec + 1
  repTarefa = T
  rep_tarefa_passo(agora, false)                                  -- primeira fatia ja agora; o resto nos proximos ticks
end

local function rep_ler(agora, papel)
  if agora - repUltLeitura < REP_LEITURA then return end
  repUltLeitura = agora
  local count = repDono == papel and #CO.replica_inputs or 1
  for index = 1, count do
    local path = CO.replica_inputs[index]
    local t = ler(path)
    if t and t ~= "" and t ~= repUltimoIn[path] then
      local inteiro = t:match("^(.-)%$%s*$")
      if not inteiro then
        repStats.parcial = repStats.parcial + 1                   -- arquivo parcial: tenta de novo na proxima leitura
      else
        repUltimoIn[path] = t
        if index == 1 or inteiro:match("^%d+|%d+|%a+|E|") then
          local ok, err = pcall(rep_aplicar, inteiro, agora, papel)
          if not ok and not repErroLogado then
            repErroLogado = true
            log("replica: erro ao aplicar snapshot: " .. tostring(err))
          end
        end
      end
    end
  end
end

-- sufixo do batimento: quem e o dono do estado, epoca, versao (enviada se sou o dono, aplicada se nao) e pedido
local function rep_hb_texto(papel)
  local versao = (repDono == papel) and repSeq or repVersaoAplicada
  return string.format("|own|%s|%d|%d|%d", repDono, repEpoca, versao, repPedido and 1 or 0)
end

-- batimento recebido do outro PC (chamado pelo codigo que le coop_in.txt)
local function rep_hb_receber(t, agora, papel)
  local d, e, v, r = t:match("|own|(%a+)|(%d+)|(%d+)|(%d)")
  if not d then return end
  e, v, r = tonumber(e), tonumber(v), tonumber(r)
  repPeer = { dono = d, epoca = e, versao = v, req = r, t = agora }
  if e > repEpoca then
    -- o outro PC assumiu o estado numa epoca mais nova: passo a ser receptor
    local eraDono = (repDono == papel)
    repDono, repEpoca, repPedido, repEnviado = d, e, false, {}
    repVersaoAplicada, repLacuna = 0, 1000          -- epoca nova: so fico em dia depois de um snapshot completo
    if eraDono then CO.esp_orfaos(tonumber(t:match("|ta|(%d+)") or ""), agora) end      -- v124
    if eraDono then log(string.format("replica: o outro PC assumiu o estado do mundo (epoca %d); passo a receber", e)) end
  elseif e == repEpoca and d ~= repDono then
    repDono = "host"                      -- empate improvavel: o host decide
  end
  -- o outro PC me pediu o mundo completo e eu sou o dono: o proximo snapshot sai completo
  if r == 1 and repDono == papel and e == repEpoca and (agora - repUltKey) >= 1000 then
    repKForcado = true
  end
end

-- sou elegivel (relogio andando) mas nao sou o dono: preciso do estado antes de enviar qualquer coisa
local function rep_tentar_assumir(agora, papel)
  if CO.sou_extra() then return end                   -- 3-4 jogadores: so o host e o jogador 2 mandam no mundo
  if not repPeer.dono then return end                  -- ainda nao ouvi o outro PC nesta conexao: espera
  if (agora - repPeer.t) < 1500 then
    -- o dono esta vivo: pede o mundo completo e so assume quando ele chegar (rep_aplicar)
    if not repPedido then
      repPedido, repPedidoEm = true, agora
      repStats.pedidos = repStats.pedidos + 1
      log("replica: pedindo o mundo completo ao dono (" .. tostring(repDono) .. ") antes de assumir")
    end
  else
    -- o dono nao da noticias (batalha/menu): so assume se o meu mundo ja estava em dia com o que ele anunciou
    if repLacuna <= 8 and repVersaoAplicada >= (repPeer.versao or 0) - 4 and CO.esp_silencio_ok(agora) then
      rep_assumir(agora, papel, "o dono esta sem noticias e meu mundo estava em dia (v" .. repVersaoAplicada .. ")")
    elseif agora - repAvisoAtrasado > 5000 then
      repAvisoAtrasado = agora
      log("replica: copias por fazer: " .. #CO.E.falta .. " faltando, " .. #CO.E.errado .. " diferentes, " .. CO.contar(CO.E.col) .. " com numero gasto")
      log(string.format("replica: NAO assumo: meu mundo esta desatualizado (v%d, v%d anunciada, %d snapshots perdidos) e o dono nao responde",
          repVersaoAplicada, repPeer.versao or 0, repLacuna))
    end
  end
end

-- (receptor) grupos que estavam perto de mim e sumiram: provavelmente fui eu que destrui; avisa o dono
local function rep_vigiar(agora)
  if agora - RV.vigiaT < 1000 then return end
  local pausa = agora - RV.vigiaT
  RV.vigiaT = agora
  if pausa > 3000 and next(RV.perto) ~= nil then
    -- ficamos sem ticks (batalha/menu/acampamento): esse tempo nao conta, senao o grupo derrotado "sairia do raio"
    for _, v in pairs(RV.perto) do v.t = v.t + pausa end
  end
  local apagar = {}
  for id, v in pairs(RV.perto) do
    if agora - v.t > 4000 then
      apagar[#apagar + 1] = id                                   -- saiu do meu raio: nao e comigo
    else
      local okA, ativo = pcall(game.party_is_active, id)
      if okA and ativo ~= true then
        RV.eventos[#RV.eventos + 1] = { id = id, h = v.h, t = agora }
        CO.E.mortos[id] = agora                                   -- v123
        repStats.evenv = repStats.evenv + 1
        apagar[#apagar + 1] = id
      end
    end
  end
  for _, id in ipairs(apagar) do RV.perto[id] = nil end        -- (nao se mexe na tabela durante o pairs)
end

local function rep_enviar_eventos(agora, papel)
  if #RV.eventos == 0 or agora - RV.evT < 250 then return end
  RV.evT = agora
  local rm, restam = {}, {}
  for _, m in ipairs(RV.eventos) do
    if agora - m.t < 3000 then                                   -- reenvia por 3 s (o arquivo guarda so a ultima mensagem)
      rm[#rm + 1] = m.id .. ":" .. m.h
      restam[#restam + 1] = m
    end
  end
  RV.eventos = restam
  if #rm == 0 then return end
  repSeq = repSeq + 1
  escrever("coop_snap_out.txt", string.format("%d|%s|E|%d|0|#%s$", repSeq, papel, repEpoca, table.concat(rm, ",")))
end

-- =================================================================================
-- v123: UM RELOGIO SO E UM MUNDO SO (teste de 27/12: os dois jogadores viam mapas diferentes)
-- Causa 1: cada PC so andava o tempo quando o SEU jogador andava, e nada igualava os dois (15 h de diferenca).
-- Causa 2: a replica so mexia em grupos que ja existiam nos dois PCs. Lorde que renasce, bandido, caravana e aldeao
--          nasciam em cada PC por conta propria (no fim: 178 iguais e 195 diferentes ou so de um lado).
-- RELOGIO (CO.seg_*): o batimento leva "|mov|1" quando o meu tempo anda por minha causa. O outro, se estiver parado
--   no mapa, descansa (rest_for_hours_interactive) e o tempo dele anda junto. Quem volta de batalha/menu atrasado
--   alcanca o outro acelerado, sem poder ser atacado ("Sincronizando o tempo...").
-- MUNDO (CO.esp_*): so o dono do estado cria grupos e resolve as batalhas da IA; no outro PC os scripts do modulo
--   que criam grupos nao rodam (slot 917 do grupo do jogador = 1). Quem recebe compara a lista completa, pede o que
--   falta ("|falta|ids") e cria a copia com o MESMO numero, tropas, faccao, lider e origem.
--   O numero do grupo no motor so cresce e nunca se repete: para criar o grupo 500 cria-se e apaga-se ate chegar la.
--   Numero que ja passou aqui: "|col|ids" e o dono troca o numero do grupo dele (CO.esp_renumerar).
-- Slots: 917 (grupo do jogador) = este PC so recebe; 918 = modelo do grupo no dono + 1; 919 = lider no dono + 1.
-- =================================================================================
CO.SEG = {}
CO.peerMov, CO.meuMov = false, false

-- v135 (pedido): CADA JOGADOR TEM O SEU RELOGIO. Um pausa quando quiser e o outro segue; a hora e o dia podem ser
-- diferentes. Ninguem mais e obrigado a esperar ("Sincronizando o tempo...") nem tem o tempo andando porque o outro
-- anda. O que continua um so e o MUNDO (grupos, feudos, guerras, relacoes): quem manda nele e o dono do estado, e se
-- o dono parar o tempo o outro assume (calcular_autoridade). Nada aqui chama rest_for_hours.
-- Hora absoluta NUNCA vai para o outro PC: mandar "ha quantas horas" ou "faltam quantas" (|rk| or=, prisao).
function CO.seg_zerar()
  CO.SEG, CO.ordVista = {}, {}
  CO.peerMov, CO.meuMov = false, false
end

function coop_seg_segue() return false, CO.peerMov end

-- estou no mapa com o tempo parado e sem encontro nenhum
function CO.tempo_parado()
  return CO.SEG.t0 ~= nil and not CO.SEG.corre and not CO.meuEstado and CO.SEG.parouT ~= nil and getTime() - CO.SEG.parouT > 400
end

-- v135: jogando em dupla e o auxiliar foi fechado (ou a conexao caiu): antes nada avisava e cada um seguia num mundo
function CO.aux_tick(agora)
  local st = ultimoStatus
  if CO.conectado then CO.auxVi, CO.auxT = true, nil; return end
  if not (CO.auxVi and st) then return end
  CO.auxT = CO.auxT or agora
  if agora - CO.auxT < 6000 or agora - (CO.auxAviso or -1e9) < 90000 then return end
  CO.auxAviso = agora
  if not coop_aux_vivo(st) then
    log("aviso: o programa auxiliar foi fechado no meio do jogo")
    pcall(game.display_message, TR("O programa auxiliar do coop foi fechado: os dois jogos nao estao mais ligados. Feche o jogo e abra pelo coop_launcher.",
      "The coop helper program was closed: the two games are no longer linked. Close the game and open it with coop_launcher.",
      "Coop yard\196\177mc\196\177 program\196\177 kapat\196\177ld\196\177: iki oyun art\196\177k ba\196\159l\196\177 de\196\159il. Oyunu kapat\196\177n ve coop_launcher ile a\195\167\196\177n."), 0xFF5555)
  else
    CO.auxVi = nil                                              -- uma vez por conexao (quem segue sozinho nao e incomodado)
    log("aviso: sem conexao com o outro jogador (" .. tostring(st.state) .. ")")
    pcall(game.display_message, TR("Voce nao esta mais conectado ao outro jogador: o que acontecer agora nao passa para o jogo dele.",
      "You are no longer connected to the other player: what happens now does not reach their game.",
      "Art\196\177k di\196\159er oyuncuya ba\196\159l\196\177 de\196\159ilsiniz: \197\159imdi olanlar onun oyununa ge\195\167mez."), 0xFFAA33)
  end
end

-- so mede: o meu tempo anda? (|mov| no batimento) e a diferenca de hora (log)
function CO.seg_tick(agora, data)
  local G = CO.SEG
  data = tonumber(data) or 0
  if G.ult and (agora - G.ult > 700 or agora < G.ult) then G.t0, G.corre, G.parouT = nil, false, nil end     -- voltei de menu/batalha
  G.ult = agora
  if not G.t0 then
    G.t0, G.d0 = agora, data
  elseif agora - G.t0 >= 100 then
    G.corre = (data - G.d0) > 0.0005
    G.t0, G.d0 = agora, data
    if G.corre then G.parouT = nil elseif not G.parouT then G.parouT = agora end
  end
  CO.meuMov = G.corre and true or false
  if CO.peerData then CO.segFalta = CO.peerData - data end
end

-- ---------------------------------------------------------------------------------
function CO.esp_novo()
  return { falta = {}, errado = {}, col = {}, desc = {}, fila = {}, comp = {}, mortos = {}, aus = {}, fora = {}, trp = {},
           trpVi = {}, ped = {}, pedQ = {}, rr = 1, topo = 0, mx = 0, pediuT = {}, criados = 0, acertos = 0, renum = 0, tirados = 0 }
end
CO.E = CO.esp_novo()
CO.presoOutro = CO.presoOutro or {}

function CO.esp_zerar()
  CO.E = CO.esp_novo()
  CO.presoOutro, CO.presMeu = {}, ""
  CO.espConT = nil
end

-- mundo carregado: lorde "preso" num grupo que nao existe mais (o do outro jogador, que nao fica no save) volta a ser livre
function CO.esp_mundo_novo()
  local F, papel = CO.faixas(), ultimoStatus and ultimoStatus.role
  for t = F.heroiIni, F.damaIni - 1 do
    local p = CO.slot_t(t, 8)
    if CO.slot_t(t, 2) == 2 and ((p > (rep_max_fixa() or 1e9) and not CO.grupo_existe(p)) or
       (papel == "join" and p == 0)) then pcall(game.troop_set_slot, t, 8, -1) end     -- (PC2: esta preso com o PC1: o |pres| diz)
  end
  CO.comp_bandeiras()
end

function CO.slot_g(id, n)
  local ok, v = pcall(game.party_get_slot, 0, id, n)
  return ok and CO.num(v) or 0
end

function CO.slot_t(t, n)
  local ok, v = pcall(game.troop_get_slot, 0, t, n)
  return ok and CO.num(v) or 0
end

function CO.esp_modelo(id)
  local m = CO.slot_g(id, 918)
  if m > 0 then return m - 1 end
  local ok, t = pcall(game.party_get_template_id, 0, id)
  return ok and CO.num(t) or -1
end

function CO.esp_lider(id)
  local m = CO.slot_g(id, 919)
  if m > 0 then return m - 1 end
  local okN, ns = pcall(game.party_get_num_companion_stacks, 0, id)
  if not okN or (CO.num(ns) or 0) < 1 then return -1 end
  local ok, s = pcall(game.party_stack_get_troop_id, 0, id, 0)
  s = ok and CO.num(s) or -1
  if s < 0 then return -1 end
  local okH, h = pcall(game.troop_is_hero, s)
  return (okH and h == true) and s or -1
end

-- grupos que o mundo cria e apaga sozinho (os de missao, gado e jogador ficam de fora)
function CO.esp_efemero(id)
  if not CO.espTpl then
    CO.espTpl = {}
    for _, n in ipairs({ "looters", "manhunters", "steppe_bandits", "taiga_bandits", "desert_bandits", "forest_bandits",
        "mountain_bandits", "sea_raiders", "deserters", "village_farmers", "kingdom_caravan_party", "kingdom_hero_party",
        "steppe_bandit_lair", "taiga_bandit_lair", "desert_bandit_lair", "forest_bandit_lair", "mountain_bandit_lair", "sea_raider_lair" }) do
      local v = CO.id("ID_party_templates.py", "pt_" .. n)
      if v then CO.espTpl[v] = n end
    end
  end
  return CO.espTpl[CO.esp_modelo(id)] ~= nil
end

function CO.esp_na_minha(t)                                    -- a tropa esta no MEU grupo?
  local mp = game.const.p_main_party
  local _, ns = pcall(game.party_get_num_companion_stacks, 0, mp)
  for s = 0, (CO.num(ns) or 0) - 1 do
    local ok, tr = pcall(game.party_stack_get_troop_id, 0, mp, s)
    if ok and tr == t then return true end
  end
  return false
end

function CO.esp_presos(id)
  local P, F = {}, CO.faixas()
  local _, ns = pcall(game.party_get_num_prisoner_stacks, 0, id)
  for s = 0, (CO.num(ns) or 0) - 1 do
    local _, tr = pcall(game.party_prisoner_stack_get_troop_id, 0, id, s)
    local _, sz = pcall(game.party_prisoner_stack_get_size, 0, id, s)
    tr, sz = CO.num(tr), CO.num(sz) or 0
    if tr and sz > 0 and not (tr >= F.heroiIni and tr <= F.heroiFim) then P[#P + 1] = tr .. "." .. sz end
  end
  return table.concat(P, ",")
end

function CO.esp_presos_aplicar(id, lista)
  if CO.esp_presos(id) == lista then return end
  local quer, tem = {}, {}
  for t, n in (lista or ""):gmatch("(%d+)%.(%d+)") do quer[tonumber(t)] = (quer[tonumber(t)] or 0) + tonumber(n) end
  for t, n in CO.esp_presos(id):gmatch("(%d+)%.(%d+)") do tem[tonumber(t)] = (tem[tonumber(t)] or 0) + tonumber(n) end
  for t, n in pairs(tem) do if n > (quer[t] or 0) then pcall(game.party_remove_prisoners, id, t, n - (quer[t] or 0)) end end
  for t, n in pairs(quer) do if n > (tem[t] or 0) then pcall(game.party_add_prisoners, id, t, n - (tem[t] or 0)) end end
end

-- dono: tudo o que o outro PC precisa para ter este grupo igual
function CO.esp_descrever(id)
  if id == ghost or not CO.grupo_existe(id) then return nil end
  if not pcall(game.party_get_position, 0, id) then return nil end
  local x, y = math.floor(game.pos0.o.x * 100 + 0.5), math.floor(game.pos0.o.y * 100 + 0.5)
  local okF, fac = pcall(game.store_faction_of_party, 0, id)
  local okI, ic = pcall(game.party_get_icon, 0, id)
  local okA, at = pcall(game.party_get_attached_to, 0, id)
  at = okA and CO.num(at) or 0
  local lider = CO.esp_lider(id)
  local cmd = CO.slot_g(id, 30)
  if cmd >= 0 then cmd = CO.alvo_dono(cmd, true) end
  pcall(game.str_store_party_name, 5, id)
  local nome = tostring(game.s5 or ""):gsub("[|\r\n:;~#@$]", " ")
  return table.concat({ id, CO.esp_modelo(id), okF and CO.num(fac) or 0, CO.slot_g(id, 0), CO.slot_g(id, 123), CO.slot_g(id, 126), cmd,
    okI and CO.num(ic) or -1, lider, lider >= 0 and CO.slot_t(lider, CO.BAN_SLOT) or 0, x, y, at > 0 and at or 0,
    CO.pilhas(id), CO.esp_presos(id), nome }, ":")
end

function CO.esp_ler(txt)
  local c = {}
  for v in (txt .. ":"):gmatch("([^:]*):") do c[#c + 1] = v end
  if #c < 16 or not tonumber(c[1]) then return nil end
  local function n(i) return tonumber(c[i]) or 0 end
  return { id = n(1), tpl = n(2), fac = n(3), tipo = n(4), casa = n(5), ult = n(6), cmd = n(7), icone = n(8), lider = n(9), ban = n(10),
           x = n(11) / 100, y = n(12) / 100, at = n(13), comp = c[14], pris = c[15], nome = c[16] }
end

-- deixa o grupo local "id" igual a descricao d. novo = acabou de ser criado aqui
function CO.esp_aplicar(id, d, novo)
  local function slot(n, v) if CO.slot_g(id, n) ~= v then pcall(game.party_set_slot, id, n, v) end end
  local okT, tpl = pcall(game.party_get_template_id, 0, id)
  local outroGrupo = novo or CO.esp_modelo(id) ~= d.tpl or CO.esp_lider(id) ~= d.lider
  slot(918, (okT and tpl == d.tpl) and 0 or d.tpl + 1)
  local fac = CO.tf(d.fac)
  local okF, f = pcall(game.store_faction_of_party, 0, id)
  if not (okF and f == fac) then pcall(game.party_set_faction, id, fac) end
  slot(0, d.tipo); slot(123, d.casa); slot(126, d.ult)
  if d.cmd < -1 or d.cmd > 0 then slot(30, CO.alvo_local(d.cmd, game.const.p_main_party) or -1) else slot(30, -1) end
  if outroGrupo then
    if d.icone >= 0 then pcall(game.party_set_icon, id, d.icone) end
    if novo then pcall(game.party_clear, id) end
    if CO.slot_g(id, 919) == 0 then
      local velho = novo and -1 or CO.esp_lider(id)
      if velho >= 0 and velho ~= d.lider then
        pcall(game.party_remove_members, id, velho, 1)
        if CO.slot_t(velho, 10) == id then pcall(game.troop_set_slot, velho, 10, -1) end
      end
    end
    slot(919, 0)
    if d.lider >= 0 then
      if CO.esp_na_minha(d.lider) then
        slot(919, d.lider + 1)                                   -- o mesmo companheiro anda comigo: o grupo fica sem ele
      else
        local p = CO.slot_t(d.lider, 10)
        if p > 0 and p ~= id and CO.grupo_existe(p) and CO.esp_lider(p) == d.lider then pcall(game.party_remove_members, p, d.lider, 1) end
        if CO.esp_lider(id) ~= d.lider then pcall(game.party_add_leader, id, d.lider) end
      end
      pcall(game.troop_set_slot, d.lider, 28, 1)                 -- slot_troop_spawned_before
    end
    if d.lider >= 0 or not novo or CO.slot_g(id, 918) > 0 then pcall(game.party_set_name, id, d.nome) end
    if d.tipo == 11 or d.tipo == 15 then                         -- caravana/aldeoes: precos (sem isto a troca zerava os da cidade)
      for s = 250, 283 do
        local v = d.casa > 0 and CO.slot_g(d.casa, s) or 0
        pcall(game.party_set_slot, id, s, v > 0 and v or 1000)
      end
    end
    if d.tipo == 15 and d.casa > 0 then pcall(game.party_set_slot, d.casa, 122, id) end    -- slot_village_farmer_party
    if d.tipo == 18 then
      for t = (CO.id("ID_party_templates.py", "pt_steppe_bandits") or 8), (CO.id("ID_party_templates.py", "pt_deserters") or 14) - 1 do
        local okL, l = pcall(game.party_template_get_slot, 0, t, 3)
        if okL and l == d.tpl then pcall(game.party_template_set_slot, t, 4, id) end
      end
      if CO.covis_tpl()[d.tpl] then CO.covil_unico(id, d) end       -- v135
    end
    CO.E.acertos = CO.E.acertos + (novo and 0 or 1)
  end
  if d.lider >= 0 and CO.slot_g(id, 919) == 0 then
    if CO.slot_t(d.lider, 10) ~= id then pcall(game.troop_set_slot, d.lider, 10, id) end
    if CO.slot_t(d.lider, 8) >= 0 then pcall(game.troop_set_slot, d.lider, 8, -1) end
    if d.ban > 0 and (outroGrupo or CO.slot_t(d.lider, CO.BAN_SLOT) ~= d.ban) then
      pcall(game.troop_set_slot, d.lider, CO.BAN_SLOT, d.ban)
      pcall(game.party_set_banner_icon, id, CO.bandeira_icone(d.ban))
    end
  end
  if CO.pilhas(id) ~= d.comp then CO.pilhas_aplicar(id, d.comp) end
  CO.esp_presos_aplicar(id, d.pris)
  CO.E.comp[id] = CO.pilhas(id)
end

-- cria um grupo qualquer e devolve o numero dele
function CO.esp_nascer(tpl)
  local mp, E = game.const.p_main_party, CO.E
  pcall(game.set_spawn_radius, 0)
  game.reg0 = -1
  -- v124: nasce numa cidade fixa, nunca em volta do jogador (um grupo mal posicionado aparecia em cima dele)
  if not pcall(game.spawn_around_party, game.const.p_town_1 or mp, tpl) then return nil end
  local r = CO.num(game.reg0)
  if not r or r <= (rep_max_fixa() or 0) then return nil end
  if r > E.topo then E.topo = r end
  return r
end

-- gasta numeros ate o contador do motor chegar em "ate" (no maximo n por vez). true = chegou
function CO.esp_queimar(ate, n)
  local E, tpl = CO.E, CO.id("ID_party_templates.py", "pt_looters") or game.const.pt_looters
  while E.topo < ate and n > 0 do
    local r = CO.esp_nascer(tpl)
    if not r then return false end
    pcall(game.remove_party, r)
    n = n - 1
  end
  return E.topo >= ate
end

function CO.esp_ver_topo()
  local E = CO.E
  for _, e in ipairs(repLista) do if e.id > E.topo then E.topo = e.id end end
  if ghost and ghost > E.topo then E.topo = ghost end
  for _, I in pairs(CO.XJ.img) do if I.id > E.topo then E.topo = I.id end end
end

-- v135 (teste 28/12: 2 covis no mesmo lugar no PC1, 1 no PC2): o covil nasce ESCONDIDO (pf_disabled) e cada PC so mostra
-- o dele quando o jogador passa perto. party_is_active e falso para grupo escondido: quando o outro PC descobria o
-- covil, aqui ele "nao existia", o dono trocava o numero e nascia uma copia ao lado do escondido.
function CO.covis_tpl()
  if not CO.covTpl then
    CO.covTpl = {}
    for _, n in ipairs({ "steppe", "taiga", "desert", "forest", "mountain" }) do
      local v = CO.id("ID_party_templates.py", "pt_" .. n .. "_bandit_lair")
      if v then CO.covTpl[v] = true end
    end
    local v = CO.id("ID_party_templates.py", "pt_sea_raider_lair")
    if v then CO.covTpl[v] = true end
  end
  return CO.covTpl
end

-- covis deste mundo: escondidos, visiveis = { [id] = modelo }. A lista do motor tem os escondidos e nao tem os removidos
function CO.covis()
  local O, V, T, maxFixa = {}, {}, CO.covis_tpl(), rep_max_fixa() or 1e9
  local ok, e = pcall(function()
    for id in game.partiesI() do
      if id > maxFixa and id ~= ghost then
        local m = CO.esp_modelo(id)
        if T[m] then if CO.grupo_existe(id) then V[id] = m else O[id] = m end end
      end
    end
  end)
  if not ok then aviso_unico("covis", "covis: erro ao listar: " .. tostring(e)) end
  return O, V
end

-- o outro PC mostra o covil id (h = identidade, tpl = modelo): se aqui e o MESMO, escondido, so aparece. true = apareceu
function CO.covil_revelar(id, h, tpl, O)
  O = O or CO.covis()
  if not O[id] or (tpl and O[id] ~= tpl) or (h and CO.ident(id) ~= h) then return false end
  pcall(game.party_set_flags, id, 0x100, 0)                       -- pf_disabled
  pcall(game.party_set_flags, id, 0x4000, 1)                      -- pf_always_visible
  if not CO.grupo_existe(id) then return false end
  O[id] = nil
  repProxScan = 0
  CO.covis_sei()[id] = true
  log("mundo unico: o outro jogador descobriu o covil " .. id .. ": aparece aqui tambem")
  return true
end

-- covis que os DOIS PCs ja viram: se um destes some no dono, foi destruido. Os outros eu acabei de descobrir
function CO.covis_sei()
  local E = CO.E
  if not E.cov then
    local _, V = CO.covis()
    E.cov = {}
    for id in pairs(V) do E.cov[id] = true end
  end
  return E.cov
end

-- chegou o covil "id" do dono: outro do mesmo tipo que eu tenha escondido (o jogo so tem um de cada tipo), ou no mesmo
-- lugar, sai
function CO.covil_unico(id, d)
  local O, V = CO.covis()
  local function tirar(p, oculto)
    if p == id or p == CO.renumDe or (CO.mAlvo and CO.mAlvo[p]) then return end
    if COOP_YAMA.oponente(p) == game.const.p_main_party or tostring(CO.meuEstado or ""):find(":" .. p, 1, true) then return end
    if oculto then pcall(game.party_set_flags, p, 0x100, 0)
    else
      if not pcall(game.party_get_position, 0, p) then return end
      local dx, dy = game.pos0.o.x - d.x, game.pos0.o.y - d.y
      if dx * dx + dy * dy > 0.25 then return end
    end
    log("mundo unico: covil " .. p .. " sai: vale o " .. id .. " do outro PC")
    remover_seguro(p)
  end
  for p, m in pairs(O) do if m == d.tpl then tirar(p, true) end end
  for p, m in pairs(V) do if m == d.tpl then tirar(p, false) end end
end

-- receptor: chegou a lista completa do dono
function CO.esp_completo(T, agora)
  local E, maxFixa = CO.E, rep_max_fixa()
  if not maxFixa then return end
  CO.esp_ver_topo()
  local falta, errado, col = {}, {}, {}
  local cov, ocultos = CO.covis_sei(), nil
  for id, h in pairs(T.visto) do
    if id > maxFixa and id ~= T.principal and id ~= ghost and not CO.grupo_existe(id) then      -- v135: covil escondido aqui
      ocultos = ocultos or CO.covis()
      CO.covil_revelar(id, h, nil, ocultos)
    end
    if cov[id] == nil and CO.grupo_existe(id) and CO.covis_tpl()[CO.esp_modelo(id)] then cov[id] = true end
    if id > maxFixa and id ~= T.principal then
      if id == ghost or CO.XJ.eh(id) then col[id] = true
      elseif not CO.grupo_existe(id) then
        if E.mortos[id] and agora - E.mortos[id] < 60000 then
          local ja = false
          for _, m in ipairs(RV.eventos) do ja = ja or m.id == id end
          if not ja then RV.eventos[#RV.eventos + 1] = { id = id, h = h, t = agora } end    -- fui eu que destrui: avisa de novo
        elseif id <= E.topo then col[id] = true
        else falta[#falta + 1] = id end
      elseif CO.ident(id) ~= h then errado[#errado + 1] = id end
    end
  end
  table.sort(falta); table.sort(errado)
  E.falta, E.errado, E.col, E.completoT = falta, errado, col, agora
  local aus = {}
  for _, e in ipairs(repLista) do
    local id = e.id
    if not T.visto[id] and id > maxFixa and id ~= ghost and CO.grupo_existe(id) and CO.esp_efemero(id) and
       not (CO.mAlvo and CO.mAlvo[id]) then                      -- v132: alvo de uma missao minha fica
      if not cov[id] and CO.covis_tpl()[CO.esp_modelo(id)] then
        -- v135: covil que EU descobri agora: o dono ainda o tem escondido (ou nao tem): entrego para ele, nao apago
        E.orf = E.orf or {}
        if not E.orf[id] then
          local d = CO.esp_descrever(id)
          if d then E.orf[id] = { txt = d, t = agora }; log("mundo unico: descobri o covil " .. id .. ": avisando o outro PC") end
        end
      else
      aus[id] = (E.aus[id] or 0) + 1
      if aus[id] >= 2 and rep_remover_grupo(id, CO.ident(id), T.meuX, T.meuY, T.principal) then E.tirados = E.tirados + 1 end
      end
    end
  end
  E.aus = aus
end

-- receptor: tudo o que o dono tem ja existe aqui? (so entao posso assumir o mundo)
function CO.esp_pronto(agora)
  local E = CO.E
  if E.completoT and #E.falta == 0 and #E.errado == 0 and next(E.col) == nil then return true end
  if #E.falta > 0 then return false end                          -- v124: com copias faltando, nunca
  return repPedidoEm > 0 and agora - repPedidoEm > 20000
end

-- PC2: o grupo que me mostra o outro jogador so nasce depois das copias (senao ele gasta o numero de um grupo do dono)
-- v130 (teste 27/12): com o host numa batalha/menu a lista nunca chega: por 15 s eu nao sabia da luta dele, abria o
-- menu de cerco do jogo base e cada um lutava sozinho. Se ele avisa onde esta (est), nao ha o que esperar
function CO.esp_fantasma_ok(agora, papel, est)
  if papel ~= "join" then return true end
  CO.espConT = CO.espConT or agora
  if est then return true end
  if agora - CO.espConT > 15000 then return true end
  return CO.E.completoT ~= nil and #CO.E.falta == 0
end

-- v124: anexar nao leva o grupo ate a cidade: ao sair ele aparecia onde estava antes (os lordes "nascendo" em cima do
-- jogador). Vai para a posicao da cidade e so entao entra nela
function CO.esp_anexar(id, centro)
  if pcall(game.party_get_position, 0, centro) then
    pcall(game.party_set_position, id, game.pos.new({ o = vector3.new({ x = game.pos0.o.x, y = game.pos0.o.y, z = 0 }) }))
  end
  return pcall(game.party_attach_to_party, id, centro)
end

-- v124: posso assumir sem o dono (batalha/menu)? So com TODAS as copias feitas: quem assumia com grupos faltando os
-- esquecia, e o outro PC os apagava ao voltar (foi assim que os lordes sumiram)
function CO.esp_silencio_ok(agora)
  local E = CO.E
  if #E.falta > 0 or #E.errado > 0 then E.silT = nil; return false end
  if next(E.col) == nil then E.silT = nil; return E.completoT ~= nil end
  E.silT = E.silT or agora
  return agora - E.silT > 15000
end

-- receptor, todo tick: cria os que faltam (em ordem de numero) e acerta os diferentes
function CO.esp_receptor_tick(agora)
  local E = CO.E
  local n = 0
  while n < 6 and E.falta[1] do
    local id = E.falta[1]
    if CO.grupo_existe(id) then table.remove(E.falta, 1)
    elseif E.topo >= id then E.col[id] = true; table.remove(E.falta, 1)
    else
      local d = E.desc[id]
      if not d or agora - d.t > 8000 then
        E.pediuT[id] = E.pediuT[id] or agora
        if agora - E.pediuT[id] < 5000 then break end
        E.pediuT[id] = nil
        table.remove(E.falta, 1)                                 -- o dono nao tem mais este grupo
      else
        if not CO.esp_queimar(id - 1, 30) then break end
        if E.topo < id then
          local r = CO.esp_nascer(d.tpl) or CO.esp_nascer(game.const.pt_looters)
          if r == id then
            table.remove(E.falta, 1)
            CO.esp_aplicar(id, d, true)
            pcall(game.party_set_position, id, game.pos.new({ o = vector3.new({ x = d.x, y = d.y, z = 0 }) }))
            if d.at > 0 and d.at <= (rep_max_fixa() or 0) then CO.esp_anexar(id, d.at) end
            repComuns[id] = CO.ident(id)
            repProxScan = math.min(repProxScan, agora + 500)
            E.criados, n = E.criados + 1, n + 1
          elseif r then pcall(game.remove_party, r)
          else break end
        end
      end
    end
  end
  for _ = 1, 3 do
    local id = table.remove(E.fila, 1)
    if not id then break end
    E.fora[id] = nil
    local d, mp = E.desc[id], game.const.p_main_party
    if d and CO.grupo_existe(id) and id ~= ghost and not CO.XJ.eh(id) and id ~= mp and not (E.trp[id] and agora - E.trp[id].t < 8000)
       and COOP_YAMA.oponente(id) ~= mp and COOP_YAMA.oponente(mp) ~= id then
      CO.esp_aplicar(id, d, false)
      repComuns[id] = CO.ident(id)
      for i, v in ipairs(E.errado) do if v == id then table.remove(E.errado, i); break end end
    end
  end
end

-- receptor: voltei de um encontro/batalha: o que mudou nas tropas dos grupos perto de mim fui eu que mudei
function CO.esp_volta(agora)
  local E = CO.E
  local pausa = agora - (E.tickT or agora)
  E.tickT = agora
  if pausa >= 1500 then
    for id, antes in pairs(E.antes or {}) do
      if CO.grupo_existe(id) then
        local c = CO.pilhas(id)
        if c ~= antes then E.trp[id] = { t = agora, c = c } end
      end
    end
  end
  if pausa >= 1500 or agora - (E.antesT or 0) >= 500 then       -- como estavam os grupos perto de mim no ultimo instante
    E.antes, E.antesT = {}, agora
    for id in pairs(RV.viz) do if CO.grupo_existe(id) then E.antes[id] = CO.pilhas(id) end end
  end
end

-- dono: grupos em batalha agora, para o outro PC encerrar as que aqui ja acabaram
function CO.esp_batalhas()
  local B = {}
  for _, e in ipairs(repLista) do
    if CO.grupo_existe(e.id) and COOP_YAMA.oponente(e.id) >= 0 then B[#B + 1] = e.id end
  end
  return table.concat(B, ",")
end

function CO.esp_batalhas_aplicar(txt)
  local tem, E, mp = {}, CO.E, game.const.p_main_party
  for s in txt:gmatch("(%d+)") do tem[tonumber(s)] = true end
  local n2 = {}
  for _, e in ipairs(repLista) do
    local id = e.id
    if not tem[id] and id ~= ghost and CO.grupo_existe(id) then
      local op = COOP_YAMA.oponente(id)
      if op >= 0 and op ~= mp and op ~= ghost and not tem[op] then
        n2[id] = (E.batN and E.batN[id] or 0) + 1
        if n2[id] >= 2 then pcall(COOP_YAMA.sair, id); n2[id] = nil end
      end
    end
  end
  E.batN = n2
end

-- dono: lordes (faccao, preso de quem, tem grupo ou nao). Os dos reinos dos jogadores vao no resumo de cada um (|rk|)
function CO.esp_lordes()
  local F, L = CO.faixas(), {}
  for t = F.heroiIni, F.damaIni - 1 do
    if CO.slot_t(t, 2) == 2 then
      local okF, f = pcall(game.store_troop_faction, 0, t)
      local pr = CO.slot_t(t, 8)
      if pr == (game.const.p_main_party or 0) or CO.presoOutro[t] then pr = -9 elseif pr < 0 then pr = -1 end
      L[#L + 1] = t .. "." .. (okF and CO.num(f) or 0) .. "." .. pr .. "." .. (CO.slot_t(t, 10) > 0 and 1 or 0)
    end
  end
  return table.concat(L, ",")
end

function CO.esp_lordes_aplicar(txt)
  local c = game.const
  local S, O, mp = c.fac_player_supporters_faction, c.fac_coop_outro_reino, c.p_main_party or 0
  for st, sf, sp, sg in txt:gmatch("(%d+)%.(%d+)%.(%-?%d+)%.(%d)") do
    local t, f, pr = tonumber(st), CO.tf(tonumber(sf)), tonumber(sp)
    if CO.slot_t(t, 2) == 2 and not CO.presoOutro[t] and CO.slot_t(t, 8) ~= mp then
      local ok, fl = pcall(game.store_troop_faction, 0, t)
      if ok and fl ~= f and f ~= S and f ~= O and fl ~= S and fl ~= O then CO.troop_faccao(t, f) end
      if pr ~= -9 and CO.slot_t(t, 8) ~= pr then pcall(game.troop_set_slot, t, 8, pr) end
      if sg == "0" and CO.slot_t(t, 10) > 0 and not CO.grupo_existe(CO.slot_t(t, 10)) then pcall(game.troop_set_slot, t, 10, -1) end
    end
  end
end

-- dono: pedaco extra do snapshot: descricoes pedidas + algumas em rodizio (tropas iguais nos dois PCs)
function CO.esp_texto(chave)
  local E, D = CO.E, {}
  CO.covis_sei()                                                   -- v135: conta desde ja os que os dois veem
  while #D < 30 and E.pedQ[1] do
    local id = table.remove(E.pedQ, 1)
    E.ped[id] = nil
    local d = CO.esp_descrever(id)
    if d then D[#D + 1] = "~D" .. d; if CO.covis_tpl()[CO.esp_modelo(id)] then CO.covis_sei()[id] = true end end
  end
  local n = #repLista
  for _ = 1, math.min(6, n) do
    if E.rr > n then E.rr = 1 end
    local d = CO.esp_descrever(repLista[E.rr].id)
    E.rr = E.rr + 1
    if d then D[#D + 1] = "~D" .. d end
  end
  local K = {}
  for id, t in pairs(E.orfOk or {}) do if getTime() - t < 5000 then K[#K + 1] = id else E.orfOk[id] = nil end end
  if #K > 0 then D[#D + 1] = "~O" .. table.concat(K, ",") end
  if chave then
    D[#D + 1] = "~B" .. CO.esp_batalhas()
    D[#D + 1] = "~L" .. CO.esp_lordes()
  end
  return table.concat(D)
end

function CO.esp_receber(txt, agora)
  local E = CO.E
  for tipo, corpo in txt:gmatch("~(%u)([^~]*)") do
    if tipo == "D" then
      local d = CO.esp_ler(corpo)
      if d then
        d.t = agora
        E.desc[d.id] = d
        if not E.fora[d.id] then E.fora[d.id] = true; E.fila[#E.fila + 1] = d.id end
      end
    elseif tipo == "O" then
      for id in corpo:gmatch("(%d+)") do if E.orf and E.orf[tonumber(id)] then E.orf[tonumber(id)] = nil; CO.covis_sei()[tonumber(id)] = true end end
    elseif tipo == "B" then CO.esp_batalhas_aplicar(corpo)
    elseif tipo == "L" then CO.esp_lordes_aplicar(corpo) end
  end
end

-- dono: o outro PC ja gastou este numero: o meu grupo passa a ter um numero novo, com tudo igual
function CO.esp_renumerar(velho)
  local E, mp = CO.E, game.const.p_main_party
  if velho == ghost or velho == mp or not CO.grupo_existe(velho) or not CO.esp_efemero(velho) then return end
  if COOP_YAMA.oponente(velho) >= 0 or not CO.esp_queimar(E.mx, 60) then return end
  local okN, na = pcall(game.party_get_num_attached_parties, 0, velho)
  if okN and (CO.num(na) or 0) > 0 then return end
  local okA, at = pcall(game.party_get_attached_to, 0, velho)
  at = okA and CO.num(at) or -1
  if at > (rep_max_fixa() or 0) then return end
  local d = CO.esp_ler(CO.esp_descrever(velho) or "")
  if not d then return end
  local novo = CO.esp_nascer(d.tpl)
  if not novo then return end
  for s = 0, 499 do
    local v = CO.slot_g(velho, s)
    if v ~= CO.slot_g(novo, s) then pcall(game.party_set_slot, novo, s, v) end
  end
  local b, o, tx, ty = CO.ler_ia(velho)
  if CO.OBJ[b] then local _, oo = pcall(game.get_party_ai_object, 0, velho); o = CO.num(oo) or -1 end
  local okH, nh = pcall(game.party_get_num_prisoner_stacks, 0, velho)
  local F = CO.faixas()
  for s = (okH and CO.num(nh) or 0) - 1, 0, -1 do                 -- lordes presos com ele vao junto
    local _, tr = pcall(game.party_prisoner_stack_get_troop_id, 0, velho, s)
    tr = CO.num(tr)
    if tr and tr >= F.heroiIni and tr <= F.heroiFim then
      pcall(game.party_remove_prisoners, velho, tr, 1)
      pcall(game.party_force_add_prisoners, novo, tr, 1)
      pcall(game.troop_set_slot, tr, 8, novo)
    end
  end
  -- (a descricao esta nos meus termos: desfaz a troca de lados que o esp_aplicar faz)
  d.fac, d.cmd = CO.tf(d.fac), -1
  d.comp = d.comp:gsub("(%d+)%.", function(t) return CO.tt(tonumber(t)) .. "." end)
  if d.lider >= 0 then pcall(game.party_remove_members, velho, d.lider, 1) end
  CO.renumDe = velho                                              -- v135: (este sai logo abaixo)
  local okAp, errAp = pcall(CO.esp_aplicar, novo, d, true)
  CO.renumDe = nil
  if not okAp then error(errAp, 0) end
  for _, e in ipairs(repLista) do                                 -- quem ia atras dele vai atras do novo
    if e.id ~= velho and CO.grupo_existe(e.id) then
      if CO.slot_g(e.id, 30) == velho then pcall(game.party_set_slot, e.id, 30, novo) end
      if CO.slot_g(e.id, 5) == velho then pcall(game.party_set_slot, e.id, 5, novo) end
      local okO, oo = pcall(game.get_party_ai_object, 0, e.id)
      local okB, bb = pcall(game.get_party_ai_behavior, 0, e.id)
      if okO and okB and oo == velho and CO.OBJ[bb] then pcall(game.party_set_ai_object, e.id, novo) end
    end
  end
  pcall(game.party_set_position, novo, game.pos.new({ o = vector3.new({ x = d.x, y = d.y, z = 0 }) }))
  pcall(CO.missoes_renumerar, velho, novo)                         -- v132
  remover_seguro(velho)
  if d.lider >= 0 then pcall(game.troop_set_slot, d.lider, 10, novo); pcall(game.troop_set_slot, d.lider, 8, -1) end
  if at > 0 then pcall(game.party_attach_to_party, novo, at)
  elseif b >= 0 then
    pcall(game.party_set_ai_behavior, novo, b)
    if CO.OBJ[b] and o >= 0 and CO.grupo_existe(o) then pcall(game.party_set_ai_object, novo, o) end
    if CO.PONTO[b] then pcall(game.party_set_ai_target_position, novo, game.pos.new({ o = vector3.new({ x = tx / 100, y = ty / 100, z = 0 }) })) end
  end
  E.renum = E.renum + 1
  repProxScan = 0
end

function CO.esp_dono_tick(agora)
  local E = CO.E
  E.tickT = agora
  if #E.falta + #E.errado > 0 then E.falta, E.errado, E.col = {}, {}, {} end
  if E.mx > E.topo then CO.esp_queimar(E.mx, 30) end               -- os grupos novos nascem com numero livre nos dois PCs
  -- v123b: tropas que mudaram vao na frente (so o rodizio levava ~15 s com 370 grupos)
  E.visto, E.vr = E.visto or {}, E.vr or 1
  local n = #repLista
  for _ = 1, math.min(25, n) do
    if E.vr > n then E.vr = 1 end
    local id = repLista[E.vr].id
    E.vr = E.vr + 1
    if id ~= ghost and CO.grupo_existe(id) then
      local c = CO.pilhas(id)
      if E.visto[id] and E.visto[id] ~= c and not E.ped[id] and #E.pedQ < 60 then E.ped[id] = true; E.pedQ[#E.pedQ + 1] = id end
      if E.visto[id] == c or E.ped[id] or not E.visto[id] then E.visto[id] = c end
    end
  end
  if E.colQ and E.colQ[1] and agora - (E.colT or 0) > 200 then
    E.colT = agora
    CO.esp_renumerar(table.remove(E.colQ, 1))
  end
end

-- v124: ORFAOS = grupos que nasceram aqui (eu era o dono) e o outro PC assumiu sem nunca ter sabido deles (ta = ultimo
-- numero que ele conhecia). A descricao vai no meu batimento ate o novo dono criar o grupo la e confirmar (~O)
function CO.esp_orfaos(ta, agora)
  if not ta then return end
  local E, n = CO.E, 0
  E.orf = {}
  CO.esp_ver_topo()
  -- quem nasceu logo antes do menu/batalha ainda nao esta na lista (ela e refeita a cada ~1 s): olha os numeros seguintes
  local base = math.max(E.topo, ta)
  for id = base + 1, base + 400 do if CO.grupo_existe(id) then E.topo = id end end
  for id = ta + 1, math.min(E.topo, ta + 400) do
    if id ~= ghost and not CO.XJ.eh(id) and CO.grupo_existe(id) and CO.esp_efemero(id) and COOP_YAMA.oponente(id) ~= game.const.p_main_party then
      local d = CO.esp_descrever(id)
      if d then E.orf[id] = { txt = d, t = agora }; n = n + 1 end
    end
  end
  if n > 0 then log("mundo unico: " .. n .. " grupo(s) que o outro PC nao conhecia: entregando para ele") end
end

function CO.esp_orf_texto(agora)
  local E, L = CO.E, {}
  for id, o in pairs(E.orf or {}) do
    if agora - o.t > 60000 then E.orf[id] = nil
    elseif #L < 12 then L[#L + 1] = o.txt end
  end
  if #L == 0 then return "" end
  return "|orf|" .. E.topo .. "~" .. table.concat(L, "~")
end

-- (novo dono) cria os grupos que o outro PC entregou, cada um uma vez, com numero livre nos dois PCs
function CO.esp_orf_receber(txt, agora)
  local E = CO.E
  local topo, resto = txt:match("^(%d+)~(.*)$")
  if not topo or not CO.esp_queimar(tonumber(topo), 60) then return end
  E.orfVi, E.orfOk = E.orfVi or {}, E.orfOk or {}
  for corpo in (resto .. "~"):gmatch("([^~]*)~") do
    local d = CO.esp_ler(corpo)
    if d then
      if not (E.orfVi[d.id] and agora - E.orfVi[d.id] < 90000) then
        E.orfVi[d.id] = agora
        local cv = CO.covis_tpl()[d.tpl]                           -- v135: covil que o outro descobriu e aqui ja existe
        cv = cv and ((CO.grupo_existe(d.id) and CO.esp_modelo(d.id) == d.tpl) or CO.covil_revelar(d.id, nil, d.tpl))
        local p = d.lider >= 0 and CO.slot_t(d.lider, 10) or -1
        if not cv and not (p > 0 and CO.grupo_existe(p)) then      -- (o lorde ja tem grupo aqui: nao duplica)
          local n = CO.esp_nascer(d.tpl)
          if n then
            CO.esp_aplicar(n, d, true)
            pcall(game.party_set_position, n, game.pos.new({ o = vector3.new({ x = d.x, y = d.y, z = 0 }) }))
            if d.at > 0 and d.at <= (rep_max_fixa() or 0) then CO.esp_anexar(n, d.at) end
            E.criados = E.criados + 1
            repProxScan = 0
          end
        end
      end
      E.orfOk[d.id] = agora
    end
  end
end

function CO.fac_ativa(f)
  local ok, v = pcall(game.faction_get_slot, 0, f, 21)          -- slot_faction_state: sfs_active = 0
  return ok and CO.num(v) == 0
end

-- v124 (dono): rede de seguranca dos lordes. O numero de um grupo que nao existe mais e limpo (senao o lorde nunca
-- renasceria) e lorde livre sem grupo por mais de 50 h de jogo renasce numa cidade do reino (o jogo base faz a cada 48 h)
-- Os dois PCs contam o tempo (o dono muda); so o dono limpa e faz renascer
function CO.esp_lordes_vigia(agora, data)
  local E, F = CO.E, CO.faixas()
  if agora - (E.lvT or -1e9) < 3000 then return end
  E.lvT, E.sem = agora, E.sem or {}
  local sc, feitos = CO.script("script_coop_lorde_nascer"), 0
  local dono = not CO.conectado or repDono == CO.papel
  for t = F.heroiIni, F.damaIni - 1 do
    if CO.slot_t(t, 2) == 2 and CO.slot_t(t, 8) < 0 and t ~= game.const.trp_coop_outro_jogador and not CO.esp_na_minha(t) then
      local p = CO.slot_t(t, 10)
      if p > 0 and not CO.grupo_existe(p) then
        if dono then pcall(game.troop_set_slot, t, 10, -1) end
        p = -1
      end
      if p > 0 then E.sem[t] = nil
      else
        E.sem[t] = E.sem[t] or data
        if data < E.sem[t] then E.sem[t] = data end
        if dono and data - E.sem[t] > 50 and sc and feitos < 3 then
          local ok, f = pcall(game.store_troop_faction, 0, t)
          E.sem[t] = data
          if ok and f ~= game.const.fac_outlaws and CO.fac_ativa(f) then
            feitos = feitos + 1
            pcall(game.call_script, sc, t)
            repProxScan = 0
          end
        end
      end
    else E.sem[t] = nil end
  end
  if feitos > 0 then log("mundo: " .. feitos .. " lorde(s) sem grupo ha mais de 50 h: de volta ao mapa") end
end

-- marca no meu grupo: 1 = este PC so recebe o mundo (os scripts do modulo nao criam grupos nem resolvem batalhas da IA)
function CO.esp_marca(v)
  local mp = game.const.p_main_party
  if CO.conjTrava then v = 1 end                     -- v130: batalha conjunta em andamento
  if CO.slot_g(mp, 917) ~= v then pcall(game.party_set_slot, mp, 917, v) end
end

-- vai no meu batimento
function CO.esp_hb(agora, papel)
  local E, F = CO.E, CO.faixas()
  local t = "|mov|" .. (CO.meuMov and 1 or 0)
  if repDono ~= papel then
    local L, C, T = {}, {}, {}
    for i = 1, math.min(40, #E.falta) do L[#L + 1] = E.falta[i] end
    for i = 1, math.min(6, #E.errado) do L[#L + 1] = E.errado[i] end
    for id in pairs(E.col) do if #C < 6 then C[#C + 1] = id end end
    for id, v in pairs(E.trp) do if agora - v.t < 6000 then T[#T + 1] = id .. "/" .. v.c end end
    t = t .. "|mx|" .. E.topo .. "|falta|" .. table.concat(L, ",") .. "|col|" .. table.concat(C, ",") .. "|trp|" .. table.concat(T, "!")
  end
  if agora - (E.presT or -1e9) > 1000 then                         -- lordes presos COMIGO
    E.presT = agora
    local P = {}
    for h = F.heroiIni, F.heroiFim do
      if CO.slot_t(h, 2) == 2 and CO.slot_t(h, 8) == (game.const.p_main_party or 0) and CO.esp_preso_comigo(h) then P[#P + 1] = h end
    end
    CO.presMeu = table.concat(P, ",")
  end
  if repDono == papel then
    if E.topoA then t = t .. "|ta|" .. E.topoA end
  else t = t .. CO.esp_orf_texto(agora) end
  return t .. "|pres|" .. (CO.presMeu or "")
end

function CO.esp_preso_comigo(h)
  local mp = game.const.p_main_party
  local _, ns = pcall(game.party_get_num_prisoner_stacks, 0, mp)
  for s = 0, (CO.num(ns) or 0) - 1 do
    local ok, tr = pcall(game.party_prisoner_stack_get_troop_id, 0, mp, s)
    if ok and tr == h then return true end
  end
  return false
end

function CO.esp_hb_receber(t, agora, papel)
  local E = CO.E
  CO.peerMov = t:match("|mov|(%d)") == "1"
  if repDono == papel then
    E.mx = tonumber(t:match("|mx|(%d+)")) or E.mx
    local orf = t:match("|orf|([^|]*)")
    if orf then CO.esp_orf_receber(orf, agora) end
    for s in (t:match("|falta|([%d,]*)") or ""):gmatch("(%d+)") do
      local id = tonumber(s)
      if not E.ped[id] and #E.pedQ < 120 then E.ped[id] = true; E.pedQ[#E.pedQ + 1] = id end
    end
    E.colQ = {}
    for s in (t:match("|col|([%d,]*)") or ""):gmatch("(%d+)") do E.colQ[#E.colQ + 1] = tonumber(s) end
    for blk in ((t:match("|trp|([^|]*)") or "") .. "!"):gmatch("([^!]*)!") do
      local sid, comp = blk:match("^(%d+)/(.*)$")
      local id = tonumber(sid or "")
      if id and E.trpVi[id] ~= comp and CO.grupo_existe(id) and COOP_YAMA.oponente(id) ~= game.const.p_main_party then
        E.trpVi[id] = comp
        CO.pilhas_aplicar(id, comp)
        log("mundo: grupo " .. id .. " lutou com o outro jogador: tropas acertadas")
      end
    end
  end
  local pres = t:match("|pres|([%d,]*)")
  if pres and ghost then
    local agoraP = {}
    for s in pres:gmatch("(%d+)") do agoraP[tonumber(s)] = true end
    for h in pairs(agoraP) do
      if CO.slot_t(h, 8) ~= ghost and CO.slot_t(h, 8) ~= (game.const.p_main_party or 0) then
        local p = CO.slot_t(h, 10)
        CO.presoOutro[h] = true
        pcall(game.troop_set_slot, h, 8, ghost)
        pcall(game.troop_set_slot, h, 10, -1)
        if repDono == papel and p > (rep_max_fixa() or 1e9) and CO.grupo_existe(p) and CO.esp_lider(p) == h then remover_seguro(p) end
      end
    end
    local solto = {}
    for h in pairs(CO.presoOutro) do if not agoraP[h] then solto[#solto + 1] = h end end
    for _, h in ipairs(solto) do
      CO.presoOutro[h] = nil
      if CO.slot_t(h, 8) ~= (game.const.p_main_party or 0) then pcall(game.troop_set_slot, h, 8, -1) end
    end
  end
end

function CO.esp_log()
  local E = CO.E
  log(string.format("mundo unico: criados %d, acertados %d, tirados %d, numero trocado %d | faltam %d, diferentes %d, numero gasto %d | relogio: %+.2f h em relacao ao outro%s",
    E.criados, E.acertos, E.tirados, E.renum, #E.falta, #E.errado, CO.contar(E.col), -(CO.segFalta or 0), CO.meuMov and "" or " (meu tempo parado)"))
  E.criados, E.acertos, E.tirados, E.renum = 0, 0, 0, 0
end

-- ---------- companheiros que viraram vassalos (de um jogador ou do outro) ----------
CO.compOutro = {}
function CO.comp_faixa() local F = CO.faixas(); return F.heroiIni, F.compFim end

-- a bandeira do 1o companheiro vassalo era a posicao 135 da lista = banner_kingdom_a, a do REI NORDICO (conta errada
-- do jogo base). Uma por companheiro, nunca de reino; vale tambem para os saves que ja tem o erro
function CO.comp_bandeiras()
  local ini, fim = CO.comp_faixa()
  local pa = game.const.spr_banner_a or 243
  for t = ini, fim do
    local b = CO.slot_t(t, CO.BAN_SLOT)
    if CO.slot_t(t, 2) == 2 and b >= pa + 135 and b <= pa + 140 then
      local nb = pa + 134 - (t - ini)
      pcall(game.troop_set_slot, t, CO.BAN_SLOT, nb)
      local p = CO.slot_t(t, 10)
      if p > 0 and CO.grupo_existe(p) then pcall(game.party_set_banner_icon, p, CO.bandeira_icone(nb)) end
      CO.comp_centros(t, nb)
      log("companheiro vassalo " .. t .. ": a bandeira era a de um reino; trocada")
    end
  end
end

function CO.comp_centros(t, ban)
  local F = CO.faixas2()
  for id = F.centroIni, (game.const.p_village_1 or 92) - 1 do
    if CO.slot_g(id, 7) == t then pcall(game.party_set_banner_icon, id, CO.bandeira_icone(ban)) end
  end
end

-- companheiros vassalos do meu reino: "tropa/bandeira/fama/cultura/nome"
function CO.comp_texto()
  local ini, fim = CO.comp_faixa()
  local L = {}
  for t = ini, fim do
    local ok, f = pcall(game.store_troop_faction, 0, t)
    if CO.slot_t(t, 2) == 2 and ok and f == game.const.fac_player_supporters_faction and not CO.compOutro[t] then
      pcall(game.str_store_troop_name, 5, t)
      L[#L + 1] = t .. "/" .. CO.slot_t(t, CO.BAN_SLOT) .. "/" .. CO.slot_t(t, 7) .. "/" .. CO.slot_t(t, 14) .. "/" ..
        (tostring(game.s5 or ""):gsub("[|\r\n;=/,!~]", " "))
    end
  end
  return table.concat(L, ",")
end

function CO.comp_receber(txt)
  if not txt then return end
  local O, S = game.const.fac_coop_outro_reino, game.const.fac_player_supporters_faction
  local ini, fim = CO.comp_faixa()
  local vem = {}
  for st, sb, sr, sc, nome in txt:gmatch("(%d+)/(%-?%d+)/(%-?%d+)/(%-?%d+)/([^,]*)") do
    local t = tonumber(st)
    if t >= ini and t <= fim then
      vem[t] = true
      local okF, f = pcall(game.store_troop_faction, 0, t)
      if CO.papel == "host" and CO.slot_t(t, 2) == 2 and okF and f == S then
        vem[t] = nil                                                -- os dois deram feudo ao mesmo tempo: fica o do host
      elseif not CO.esp_na_minha(t) then
        if CO.slot_t(t, 2) ~= 2 then
          pcall(game.troop_set_slot, t, 2, 2)                       -- slto_kingdom_hero: sai das tavernas daqui
          pcall(game.troop_set_slot, t, 12, -1)
          pcall(game.troop_set_slot, t, 10, -1)
          pcall(game.troop_set_slot, t, 8, -1)
          if CO.slot_t(t, 11) <= 0 then pcall(game.troop_set_slot, t, 11, 2500) end
          pcall(game.troop_set_note_available, t, 1)
          log("companheiro " .. t .. " (" .. nome .. ") agora e lorde do reino do outro jogador")
        end
        pcall(game.troop_set_slot, t, CO.BAN_SLOT, tonumber(sb))
        pcall(game.troop_set_slot, t, 7, tonumber(sr))
        pcall(game.troop_set_slot, t, 14, tonumber(sc))
        if nome ~= "" then pcall(game.troop_set_name, t, nome) end
        if not (okF and f == O) then CO.troop_faccao(t, O) end
        if not CO.compOutro[t] then CO.comp_centros(t, tonumber(sb)) end
      end
    end
  end
  CO.compOutro = vem
end

-- dono do mundo: o companheiro que acabou de ganhar o 1o feudo aparece logo na cidade/castelo do rei, juntando tropas
function CO.comp_nascer_tick(agora)
  if agora - (CO.compNT or -1e9) < 3000 then return end
  CO.compNT = agora
  if CO.conectado and repDono ~= CO.papel then return end
  local ini, fim = CO.comp_faixa()
  local c, sc = game.const, CO.script("script_coop_lorde_nascer")
  if not sc then return end
  for t = ini, fim do
    if CO.slot_t(t, 2) == 2 and CO.slot_t(t, 28) == 0 and CO.slot_t(t, 10) <= 0 and CO.slot_t(t, 8) < 0 and not CO.esp_na_minha(t) then
      local ok, f = pcall(game.store_troop_faction, 0, t)
      if ok and (f == c.fac_player_supporters_faction or f == c.fac_coop_outro_reino) then
        pcall(game.call_script, sc, t)
        log("companheiro vassalo " .. t .. ": grupo criado (" .. CO.slot_t(t, 10) .. "), juntando tropas")
        repProxScan = 0
      end
    end
  end
end

-- dialogo "quer um feudo?": reg0 = 1 se ele ja e vassalo do outro jogador (s5 = resposta dele)
function coop_comp_bloqueio(t)
  game.reg0 = 0
  if not CO.compOutro[CO.num(t) or -1] then return end
  local n = tostring(ghostNome or "?")
  game.reg0 = 1
  game.s5 = TR("Nao posso aceitar. Ja jurei lealdade ao reino de " .. n .. " e ninguem serve a dois senhores.",
    "I cannot accept. I already swore an oath to the realm of " .. n .. ", and no one can serve two lords.",
    "Kabul edemem. " .. n .. " krall\196\177\196\159\196\177na ba\196\159l\196\177l\196\177k yemini ettim; kimse iki efendiye hizmet edemez.")
end

-- a bandeira que o outro jogador escolheu sai do lorde que a usava aqui (igual o jogo faz no PC dele)
function CO.bandeira_outro(ban)
  local F, Q = CO.faixas(), game.const.trp_coop_outro_jogador
  local fimProp = (game.const.spr_banner_a or 243) + 141
  for t = F.heroiIni, F.damaIni - 1 do
    if t ~= Q and CO.slot_t(t, CO.BAN_SLOT) == ban and ban ~= fimProp then
      pcall(game.troop_set_slot, t, CO.BAN_SLOT, fimProp)
      local p = CO.slot_t(t, 10)
      if p > 0 and CO.grupo_existe(p) then pcall(game.party_set_banner_icon, p, CO.bandeira_icone(fimProp)) end
      CO.comp_centros(t, fimProp)
      break
    end
  end
  CO.comp_centros(Q, ban)
  local sc = CO.script("script_update_troop_notes")
  if sc then pcall(game.call_script, sc, Q) end
end

local function replica_tick(agora, papel)
  repPapel = papel
  -- diagnostico: ticks por segundo (menu/acampamento/batalha derrubam esse numero)
  if repTickT0 == 0 then
    repTickT0, repTickN0 = agora, repTicks                 -- primeira passada: so marca o ponto de partida
  elseif agora - repTickT0 >= 1000 then
    local taxa = (repTicks - repTickN0) / ((agora - repTickT0) / 1000)
    repTickT0, repTickN0 = agora, repTicks
    local baixo = taxa < 50
    if baixo ~= repTickBaixo then
      log(string.format("mundo: ticks por segundo %s (%.0f/s)", baixo and "CAIU" or "voltou ao normal", taxa))
      repTickBaixo = baixo
    end
  end
  if repHoldIgnorado then
    repHoldIgnorado = false
    log("replica: coop_exp_hold.txt e ignorado (o modo 'segurar' foi removido); pode apagar o arquivo")
  end
  if agora - repMigalhaT >= 2000 then
    repMigalhaT = agora
    rep_migalha("replica ok (dono=" .. tostring(repDono) .. ", epoca " .. repEpoca .. ")")
  end
  local elegivel = (papel == "host" and autoridade == "host") or (papel == "join" and autoridade == "cliente")
  if repPedido and not elegivel then repPedido = false end
  if elegivel and repDono ~= papel then rep_tentar_assumir(agora, papel) end
  if repDono == papel then
    if not repEraDono then
      repEraDono = true
      CO.guia_soltar_todas()                           -- v125: cada grupo volta a ordem que tinha no dono anterior
      RV.cor, RV.ia = {}, {}                           -- (v40) dono nao corrige nem compara IA recebida
      RV.viz, RV.caca, RV.cacaTxt = {}, {}, ""          -- (v109) dono nao avisa perseguicao
      repEnviado, repUltKey = {}, 0                    -- ao virar dono, manda o mundo inteiro
      repTarefa = nil                                  -- (v39: sem "inercia": a IA dos grupos ja e a do dono anterior)
      repScan, repProxScan, repListaOk = nil, 0, false  -- e re-varre os grupos antes de afirmar que a lista esta completa
      log(string.format("replica: sou o dono do estado do mundo (epoca %d); enviando", repEpoca))
    end
    rep_mont_iniciar(agora, papel)
    rep_ler(agora, papel)                               -- o dono tambem le: chegam os avisos de destruicao do outro PC
    CO.caca_dono_tick(agora)                            -- v109: perseguicoes sem aviso novo acabam
    CO.fantasma_sem_batalha(agora)                      -- v111
    CO.esp_marca(0)                                     -- v123: aqui o mundo cria grupos
    local okE, errE = pcall(CO.esp_dono_tick, agora)
    if not okE then aviso_unico("espd", "mundo unico: erro (dono): " .. tostring(errE)) end
  else
    if repEraDono then
      repEraDono = false
      repMont = nil
      log("replica: deixei de ser o dono do estado; passo a receber o mundo")
    end
    CO.esp_marca(1)                                     -- v123: so recebo: nada nasce nem luta por conta propria
    local okE, errE = pcall(CO.esp_volta, agora)
    if not okE then aviso_unico("espv", "mundo unico: erro (volta): " .. tostring(errE)) end
    rep_ler(agora, papel)
    rep_vigiar(agora)
    rep_enviar_eventos(agora, papel)
    CO.caca_dono_tick(agora)                            -- v109: deixei de ser dono: devolve a IA dos que perseguiam
    CO.caca_tick(agora)                                 -- v109: grupos me perseguindo -> aviso o dono
    CO.fantasma_sem_batalha(agora)                      -- v111
  end
  if agora - repStats.ultLog >= 10000 then
    if repStats.ultLog > 0 then pcall(CO.esp_log) end
    if repStats.ultLog > 0 and (repStats.env > 0 or repStats.rec > 0 or repStats.ign > 0) then
      log(string.format("replica: enviadas %d posicoes (%d completos) | recebidos %d snapshots: aplicadas direto %d, suaves %d, nome diferente %d, perto de mim %d, ignorados %d, lidos pela metade %d | lista %d grupos | pedidos %d, trocas de dono %d | anexados %d, soltos %d, removidos %d, pulados %d, IA copiada %d | eventos: enviados %d, recebidos %d | lua %d KB",
          repStats.env, repStats.key, repStats.rec, repStats.ap, repStats.suave, repStats.nome, repStats.perto, repStats.ign, repStats.parcial, #repLista, repStats.pedidos, repStats.trocas,
          repStats.anex, repStats.solt, repStats.rem, repStats.pulo, repStats.ia, repStats.evenv, repStats.evrec, math.floor(collectgarbage("count"))))
      if repStats.rec > 0 then
        -- v109: de onde vem o "aplicadas direto" (longe = ninguem ve; salto = erro grande perto de mim)
        log(string.format("replica: detalhe: direto longe %d, direto salto %d, correcoes rapidas %d | me perseguindo agora %d, perseguindo o outro %d | atraso previsto %d ms (%d medidas)",
            repStats.apL or 0, repStats.apS or 0, repStats.rap or 0, CO.contar(RV.caca), CO.contar(CO.cacaDono), math.floor(RV.lat or 0), RV.latN or 0))
      end
      CO.guia_log()                                          -- v125
    end
    if repStats.dorm + repStats.acord + repStats.cons + repStats.dipl + repStats.feudo > 0 then
      log(string.format("mundo: bandidos parados %d, acordados %d | caravanas/aldeoes consertados %d | guerra/paz copiadas %d, feudos copiados %d",
          repStats.dorm, repStats.acord, repStats.cons, repStats.dipl, repStats.feudo))
    end
    if repDono == papel and #repLista > 0 then
      local NOMES_TIPO = { [11] = "caravanas", [13] = "herois", [15] = "aldeoes", [17] = "rebanhos", [18] = "covis", [-1] = "outros" }
      local tot = {}
      for _, e in ipairs(repLista) do tot[e.t or -1] = (tot[e.t or -1] or 0) + 1 end
      local partes = {}
      for t, n in pairs(tot) do
        partes[#partes + 1] = string.format("%s %d/%d", NOMES_TIPO[t] or ("tipo" .. t), n, repTipoMov[t] or 0)
      end
      table.sort(partes)
      log("replica: grupos por tipo (total/mudaram de posicao em 10 s): " .. table.concat(partes, ", "))
    end
    repTipoMov = {}
    repStats.env, repStats.key, repStats.rec, repStats.ap, repStats.nome, repStats.ign, repStats.perto = 0, 0, 0, 0, 0, 0, 0
    repStats.pedidos, repStats.trocas, repStats.anex, repStats.solt, repStats.rem, repStats.pulo = 0, 0, 0, 0, 0, 0
    repStats.ia, repStats.evenv, repStats.evrec, repStats.parcial, repStats.suave = 0, 0, 0, 0, 0
    repStats.apL, repStats.apS, repStats.rap = 0, 0, 0
    repStats.dorm, repStats.acord, repStats.cons, repStats.dipl, repStats.feudo = 0, 0, 0, 0, 0
    repStats.ultLog = agora
  end
end

-- v119d (relatos de jogadores: "alguns lordes e tropas ficam presos no mar / num lugar, sem andar"): vigia dos
-- grupos moveis, 20 por vez a cada 250 ms (a lista toda em poucos segundos):
--  1) grupo marcado como congelado no save (CO.CONG_SLOT) que nao esta congelado agora (o jogo caiu/fechou com ele
--     parado no dialogo/batalha/prisao do outro jogador): a IA dele volta;
--  2) grupo na agua (terreno 0 = agua, 15 = agua funda): vai para a terra mais perto.
function CO.agua(id)
  local ok, t = pcall(game.party_get_current_terrain, 0, id)
  t = ok and CO.num(t)
  return t == 0 or t == 15
end

function CO.vig_nome(id)
  pcall(game.str_store_party_name, 5, id)
  return tostring(game.s5 or id)
end

function CO.grupos_vigia(agora)
  if agora - (CO.vigT or 0) < 250 then return end
  CO.vigT = agora
  local n = #repLista
  if n == 0 then return end
  local i = CO.vigI or 1
  if i > n then i = 1 end
  for _ = 1, math.min(20, n) do
    local e = repLista[i]
    i = (i % n) + 1
    local id = e and e.id
    local okA, viva = false, false
    if id and id ~= ghost then okA, viva = pcall(game.party_is_active, id) end
    if okA and viva == true then
      if not RV.gu[id] and not CO.guD[id] and CO.guia_devolver(id) then      -- v125: guiado quando o mundo foi salvo
        CO.guVig = (CO.guVig or 0) + 1
        if CO.guVig <= 5 then log("mapa: grupo " .. id .. " estava guiado de antes; ordem devolvida") end
      end
      if not CO.congelados[id] then
        local okS, b1 = pcall(game.party_get_slot, 0, id, (CO.CONG_SLOT or 914))
        b1 = okS and CO.num(b1) or 0
        if b1 > 0 then
          local okO, o2 = pcall(game.party_get_slot, 0, id, (CO.CONG_SLOT or 914) + 1)
          o2 = okO and CO.num(o2) or 0
          pcall(game.party_set_ai_behavior, id, b1 - 1)
          if o2 - 2 >= 0 and CO.grupo_existe(o2 - 2) then pcall(game.party_set_ai_object, id, o2 - 2) end
          local okI, i2 = pcall(game.party_get_slot, 0, id, (CO.CONG_SLOT or 914) + 2)
          i2 = okI and CO.num(i2) or 0
          if i2 > 0 then pcall(game.party_set_ai_initiative, id, i2 - 1) end                  -- v127
          pcall(game.party_set_slot, id, (CO.CONG_SLOT or 914), 0)
          pcall(game.party_set_slot, id, (CO.CONG_SLOT or 914) + 1, 0)
          pcall(game.party_set_slot, id, (CO.CONG_SLOT or 914) + 2, 0)
          CO.vigSoltos = (CO.vigSoltos or 0) + 1
          if CO.vigSoltos <= 5 then log("mapa: grupo " .. CO.vig_nome(id) .. " estava parado de antes (congelado no save); IA devolvida") end
        end
      end
      if e.t == 13 then CO.ordem_vigia(id, agora) end            -- v135
      if CO.agua(id) and pcall(game.party_get_position, 0, id) then
        local x0, y0 = game.pos0.o.x, game.pos0.o.y
        if pcall(game.map_get_land_position_around_position, 1, 0, 8) then
          local x, y = game.pos1.o.x, game.pos1.o.y
          pcall(game.party_set_position, id, game.pos.new({ o = vector3.new({ x = x, y = y, z = 0 }) }))
          if CO.agua(id) then pcall(game.party_set_position, id, game.pos.new({ o = vector3.new({ x = x0, y = y0, z = 0 }) }))
          else
            CO.vigAgua = (CO.vigAgua or 0) + 1
            if CO.vigAgua <= 5 then
              log(string.format("mapa: grupo %s estava na agua em (%.1f, %.1f); levado para a terra em (%.1f, %.1f)",
                CO.vig_nome(id), x0, y0, x, y))
            end
          end
        end
      end
    end
  end
  CO.vigI = i
end

-- passos fatiados da replica, um por tick (agrupados aqui para a funcao do mundo usar menos variaveis externas)
local function replica_passos(agora)
  repTicks = repTicks + 1
  rep_varrer_passo(agora)                  -- v39: os dois PCs varrem (a regra dos bandidos parados roda nos dois)
  if repEraDono then
    rep_mont_passo(agora)
  elseif repTarefa then
    rep_tarefa_passo(agora, false)
  end
  local okGu, errGu = pcall(CO.guia_tick, repEraDono and CO.guD or RV.gu, agora)       -- v125
  if not okGu then aviso_unico("guia", "fluidez: erro: " .. tostring(errGu)) end
  if not repEraDono then
    CO.suavizar(agora)
    if CO.conectado and repDono ~= CO.papel then
      local okE, errE = pcall(CO.esp_receptor_tick, agora)       -- v123
      if not okE then aviso_unico("espk", "mundo unico: erro ao criar: " .. tostring(errE)) end
    end
  end
  pcall(CO.grupos_vigia, agora)                -- v119d
  CO.passo(agora)
end

-- v130: o batimento inteiro (posicao, relogio, bandeira, reino, tropas...)
function CO.hb_montar(txt, agora, data, papel)
  return txt .. string.format("|clk|%.3f|%.3f|%s", tonumber(data) or 0, relTaxa, relEstado) .. rep_hb_texto(papel) ..
           "|ban|" .. CO.minha_bandeira(agora) ..  -- v44: icone da minha bandeira
           CO.rk_texto(agora, papel) ..          -- v47: resumo do meu reino/feudos/vassalos/casamento
           CO.minha_party_texto(agora) ..          -- v48: meu nome e minhas tropas (para a party que me representa la)
           CO.lan_texto() ..                       -- v62: meus IPs de rede local (batalha entre jogadores)
           CO.esp_hb(agora, papel) ..            -- v123: relogio, grupos que faltam aqui, lordes presos comigo
           CO.caca_texto() ..                      -- v109: grupos me perseguindo (o dono passa a persegui-lo la)
           "|mid|" .. tostring(CO.mundo_id("join"))   -- v94: id do meu mundo (quem recebe ignora outro mundo)
end

-- v130: conectado AGORA? (o CO.conectado so muda no mapa: quem conectou com o host ja na batalha nao era visto)
function CO.con_ver()
  if CO.conectado then return true end
  local agora = getTime()
  if agora - (CO.conVerT or -1e9) < 1000 then return CO.conVer == true end
  local st = ler_pares("coop_status.txt")
  CO.conVerT = agora
  CO.conVer = (st.beat and st.role == "host" and st.peer == "1" and auxiliar_vivo(st)) and true or false
  return CO.conVer
end

-- =====================================================================================================
-- 3-4 JOGADORES (EXPERIMENTAL). O auxiliar do host aceita os jogadores 3 e 4 (lua\coop_max_jogadores.txt; ver
-- coop_tools\coop_extras.py). Tudo entre o host (1) e o jogador 2 continua igual. O jogador 3/4:
--   * recebe o mundo como o jogador 2, mas nunca vira dono dele;
--   * anda, luta contra grupos da IA (o grupo derrotado some para todos) e aparece no mapa dos outros;
--   * ainda NAO tem: batalha/duelo/doacao com outro jogador, vassalagem, reino proprio visto pelos outros.
-- Cada jogador que nao e o "outro jogador" de sempre (ghost) e um grupo-imagem: marca 909 = 7348, como o gado do outro
-- jogador (COOP_GADO): fora da replica, fora do save e removido por limpar_orfas.
-- =====================================================================================================
CO.XJ = { img = {}, lidoT = -1e9, batT = -1e9, quadroT = nil }
COOP_XJ = CO.XJ

function CO.meu_pid()
  local st = ultimoStatus
  if not st then return 0 end
  return tonumber(st.pid or "") or (st.role == "host" and 1 or 2)
end

function CO.sou_extra() return ultimoStatus ~= nil and ultimoStatus.role == "join" and CO.meu_pid() >= 3 end

-- quem manda o mundo agora (1 = host, 2 = jogador 2); so interessa ao extra
function CO.dono_real() return tonumber(ultimoStatus and ultimoStatus.dono or "") or 1 end

-- extra: nos termos do dono, s e o proprio dono e o e "o outro" dele. Para o extra o host e "o outro jogador" e o
-- jogador 2 nao tem lugar: true = fala do jogador 2 (nao aplicar)
function CO.extra_ignora(v, s, o)
  if not CO.sou_extra() then return false end
  if CO.dono_real() == 2 then return v == s end
  return v == o
end

function CO.XJ.eh(id)
  for _, I in pairs(CO.XJ.img) do if I.id == id then return true end end
  return false
end

function CO.XJ.vivo(I) return COOP_GADO.vivo(I.id) and COOP_GADO.slot(I.id, 909) == 7348 end

function CO.XJ.tirar(pid)
  local I = CO.XJ.img[pid]
  CO.XJ.img[pid] = nil
  if I and CO.XJ.vivo(I) then remover_seguro(I.id) end
end

function CO.XJ.limpar() for pid = 2, 4 do CO.XJ.tirar(pid) end end

function CO.XJ.nome(pid) return TR("Jogador ", "Player ", "Oyuncu ") .. pid end

function CO.XJ.por(I, x, y)
  I.x, I.y = x, y
  pcall(game.party_set_position, I.id, game.pos.new({ o = vector3.new({ x = x, y = y, z = 0 }) }))
end

function CO.XJ.criar(pid, x, y)
  local c = game.const
  if not pcall(game.spawn_around_party, c.p_main_party, c.pt_looters) then return nil end
  local id = tonumber(game.reg0)
  if not id or id <= 0 then return nil end
  if id > CO.E.topo then CO.E.topo = id end                       -- este numero ja foi gasto aqui
  pcall(game.party_set_slot, id, 909, 7348)
  pcall(game.party_clear, id)
  pcall(game.party_add_members, id, c.trp_looter, 1)
  pcall(game.party_set_faction, id, c.fac_neutral)
  pcall(game.party_set_ai_initiative, id, 0)
  pcall(game.party_set_ai_behavior, id, c.ai_bhvr_hold or 0)
  icone_fantasma(id)
  local I = { id = id, n = 1 }
  CO.XJ.por(I, x, y)
  log("jogador " .. pid .. " no mapa (grupo " .. id .. ")")
  return I
end

function CO.XJ.ler(pid, agora, papel)
  local X = CO.XJ
  local t = ler("coop_x_" .. pid .. ".txt") or ""
  local px, py, pn = t:match("^%d+|pos|(%-?[%d%.]+)|(%-?[%d%.]+)|(%d+)")
  px, py, pn = tonumber(px), tonumber(py), tonumber(pn)
  local pm, meu = tonumber(t:match("|mid|(%-?%d+)")), CO.mundo_id("join")
  if not (px and py) or t:match("|oc|1") or (pm and pm > 0 and meu > 0 and pm ~= meu) then X.tirar(pid); return end
  local I = X.img[pid]
  if I and not X.vivo(I) then X.img[pid] = nil; I = nil end
  if not I then
    if not CO.esp_fantasma_ok(agora, papel, nil) then return end   -- depois das copias (o numero do grupo nao pode ser gasto)
    I = X.criar(pid, px, py)
    if not I then return end
    X.img[pid] = I
  end
  I.ax, I.ay = px, py
  pn = math.max(1, math.min(999, pn or 1))
  if I.n ~= pn then
    I.n = pn
    pcall(game.party_clear, I.id)
    pcall(game.party_add_members, I.id, game.const.trp_looter, pn)
  end
  local nm = t:match("|nm|([^|\r\n]*)")
  if not nm or nm == "" then nm = X.nome(pid) end
  if I.nm ~= nm then I.nm = nm; pcall(game.party_set_name, I.id, nm) end
  local bn = tonumber(t:match("|ban|(%d+)"))
  if bn and bn ~= I.ban then I.ban = bn; pcall(game.party_set_banner_icon, I.id, bn) end
end

-- todo tick do mapa, conectado
function CO.XJ.tick(agora, papel)
  local X, eu = CO.XJ, CO.meu_pid()
  if agora - X.lidoT >= 200 or agora < X.lidoT then
    X.lidoT = agora
    for pid = 2, 4 do
      -- host: o 2 e o ghost de sempre; jogador 2: o host e o ghost e ele mesmo e o 2
      if pid ~= eu and not (papel == "host" and pid == 2) then X.ler(pid, agora, papel) end
    end
  end
  local dt = agora - (X.quadroT or agora)
  X.quadroT = agora
  local f = math.min(1, math.max(0, dt) / 1000 * 6)
  for _, I in pairs(X.img) do
    local dx, dy = I.ax - I.x, I.ay - I.y
    local d2 = dx * dx + dy * dy
    if d2 > 0.0001 and X.vivo(I) then
      if d2 > 9 then X.por(I, I.ax, I.ay) else X.por(I, I.x + dx * f, I.y + dy * f) end
    end
  end
  if agora - X.batT >= 500 or agora < X.batT then                  -- imagem nunca luta
    X.batT = agora
    for _, I in pairs(X.img) do
      if X.vivo(I) and COOP_YAMA.oponente(I.id) >= 0 then pcall(COOP_YAMA.sair, I.id) end
    end
  end
end

-- encontro no mapa: texto do aviso, ou nil = segue o caminho de sempre
function CO.XJ.encontro(p1, p2)
  for pid, I in pairs(CO.XJ.img) do
    if I.id == p1 or I.id == p2 then
      local n = tostring(I.nm or CO.XJ.nome(pid))
      return TR("Ainda nao da para interagir com " .. n .. " no modo de 3-4 jogadores.", "You cannot interact with " .. n .. " yet in 3-4 player mode.",
        "3-4 oyunculu modda hen\195\188z etkile\197\159ime ge\195\167emezsiniz: " .. n .. ".")
    end
  end
  return nil
end

function CO.XJ.so_dois()
  return TR("Os jogadores 3 e 4 ainda nao podem fazer isto com outro jogador.", "Players 3 and 4 cannot do this with another player yet.",
    "3. ve 4. oyuncu bunu ba\197\159ka bir oyuncuyla hen\195\188z yapamaz.")
end

local function mundo_tick(data)
  -- o tempo do jogo voltou: e outro mundo (jogo novo ou save carregado)
  if ultimaData and data < ultimaData - 1 then ghost = nil; alvo, atual = nil, nil; limpezaFeita = false; proximoAutoSave = nil; perfil_reiniciar(); mundoAvisado = false; rel_reiniciar(); replica_reiniciar(); CO.e2 = "esperando"; CO.e2Arq, CO.idFeito, CO.perfilExtraUlt = nil, false, nil; CO.reinos_reiniciar(); CO.pvpIni, CO.pvpHostFeito, CO.preso, CO.pvpPend = false, false, nil, nil; CO.carrega = nil; FANTASMA_OCULTO = nil end
  ultimaData = data
  if COOP_YAMA and COOP_YAMA.tick then pcall(COOP_YAMA.tick, getTime()) end   -- [yama-1] batalhas/IA orfas
  if CO.cd then pcall(CO.cd_fim, "voltei ao mapa") end   -- v117: sai da cidade/castelo/vila: o boneco la some
  do                                                     -- v117b: saque/cerco de jogador que ja nao existe
    local okF, errF = pcall(CO.feudos_conferir, getTime())
    if not okF then aviso_unico("feudos", "feudos: erro na conferencia: " .. tostring(errF)) end
  end
  if CO.retornando then                       -- v73: voltou ao mundo depois da batalha: tira a tela preta
    CO.retornando, CO.autoCarregar = nil, nil
    escrever("coop_cobrir.txt", "0\r\n")
    log("batalha: de volta ao mundo; tela preta desligada")
    -- v92: nos primeiros segundos chega o estado VELHO do outro jogador (de antes da batalha: "em encontro comigo").
    -- Ele prendia o PC1 perto da party do outro, recem-criada: o PC1 era puxado de um lugar para outro ao voltar.
    CO.livreAte = getTime() + 20000
    COOP_GADO.volta = true                    -- v121: e o mesmo mundo: o meu gado continua meu
    CO.voltouBatalha = true                   -- v94: o host nao faz o save de entrada (ver ramo do host abaixo)
  end
  exp_tempo(data)
  if not limpezaFeita and constantes_ok() then
    limpezaFeita = true
    CO.XJ.img = {}                                            -- 3-4 jogadores: as do mundo anterior (limpar_orfas tira as que sobrarem)
    limpar_orfas()
    COOP_GADO.mundo_novo()
    CO.esp_zerar(); CO.seg_zerar(); CO.esp_marca(0)          -- v123
    CO.compOutro = {}
    CO.corVerm = nil                                          -- v124
    pcall(CO.esp_mundo_novo)
  end
  -- personagem do PC2: so no cliente (quem entra no mundo de outro)
  if ultimoStatus and ultimoStatus.role == "join" then
    estiveNoMundo = true
    if not CO.trocaTentada then             -- v47: antes de tudo, o mundo do host vira "o meu lado" (uma vez)
      CO.trocaTentada = true
      local okT, errT = pcall(CO.trocar_mundo)
      if not okT then log("reinos: erro ao trocar os lados do mundo: " .. tostring(errT)) end
      pcall(CO.iniciar_reinos, "join")
    end
    if not mundoAvisado then
      mundoAvisado = true
      enviar_comando("loaded")      -- o auxiliar apaga o sg08.sav e avisa o host para nao reenviar
      log("o mundo recebido foi carregado: pedindo ao auxiliar para apagar o arquivo do save")
    end
    if CO.mundoRuim then             -- v72: mundo salvo no PC2: nada roda (nem replica nem reino) para nao estragar o do PC1
      local agoraR = getTime()
      if agoraR - (CO.mundoRuimT or -1e9) > 15000 then
        CO.mundoRuimT = agoraR
        pcall(game.display_message, TR("Este mundo foi salvo neste PC e nao pode ser usado no coop. Volte ao menu e entre de novo para receber o mundo do host.", "This world was saved on this PC and cannot be used in coop. Go back to the menu and join again to receive the host's world.",
      "Bu d\195\188nya bu bilgisayarda kaydedildi ve coop'ta kullan\196\177lamaz. Men\195\188ye d\195\182n\195\188n ve host'un d\195\188nyas\196\177n\196\177 almak i\195\167in tekrar ba\196\159lan\196\177n."), 0xFF4444)
      end
      return
    end
    perfil_tick()
    CO.pc2_tick(getTime())                -- v45: personagem (perfil) + estado do PC2 neste mundo
    local okCg, errCg = pcall(CO.carregando_tick, getTime())   -- v88: parado e escondido ate o perfil carregar
    if not okCg and not CO.carregaErro then CO.carregaErro = true; log("perfil: erro ao segurar o PC2: " .. tostring(errCg)) end
  elseif ultimoStatus and ultimoStatus.role == "host" and not CO.idFeito then
    CO.idFeito = true                      -- v45: o mundo do host ganha um id (fica no save) para o PC2 separar os mundos
    -- v130: o PC2 so entra depois do save que sai daqui a 1 s: o que ja estava em coop_in.txt e da sessao anterior DESTE
    -- mundo (mesmo id). Dizia "eu sou o dono" e o PC2 passava a calcular o mundo (Praven caiu so no PC2, teste 27/12)
    if not CO.voltouBatalha then CO.inVelho = ler("coop_in.txt") end
    local okV, idAntes = pcall(game.party_get_slot, 0, game.const.p_main_party, CO.MUNDO_SLOT)
    pcall(CO.mundo_id, "host")
    local okR, errR = pcall(CO.iniciar_reinos, "host")   -- v47: reino/lorde do outro jogador e cores
    if not okR then log("reinos: erro ao iniciar: " .. tostring(errR)) end
    -- v94: TODA vez que o host entra num mundo (carregado ou novo, depois da cabana do tutorial) ele salva 1 s depois.
    -- O auxiliar so manda o mundo ao PC2 depois desse save (comando "mundo_salvo"): o PC2 recebe o mundo certo,
    -- ja com o id. Voltando da batalha entre jogadores nao salva (o resultado ainda vai ser aplicado).
    if okV and (tonumber(idAntes) or 0) <= 0 then log("mundo: id novo neste mundo") end
    if CO.voltouBatalha then
      CO.voltouBatalha = nil                 -- (o auxiliar continua valendo o save de entrada de antes da batalha)
    else
      CO.salvarEntradaT = getTime() + 1000
    end
  end
  if CO.salvarEntradaT and getTime() >= CO.salvarEntradaT and ultimoStatus and ultimoStatus.role == "host" then
    CO.salvarEntradaT = nil
    log("mundo: o host entrou no mundo; salvando para o PC2 receber este mundo")
    autosave()
    enviar_comando("mundo_salvo")
  end

  local okA, pelaIA = pcall(CO.fantasma_andar, getTime())   -- v44: o outro jogador anda (animado) com o relogio andando
  suavizar(okA and pelaIA == true)

  local agora = getTime()
  replica_passos(agora)
  if CO.conectado then                                    -- 3-4 jogadores
    local okX, errX = pcall(CO.XJ.tick, agora, CO.papel)
    if not okX then aviso_unico("xj", "3-4 jogadores: erro: " .. tostring(errX)) end
  end
  local okSg, errSg = pcall(CO.seg_tick, agora, data)     -- v135: cada um com o seu relogio
  if not okSg then aviso_unico("seg", "relogio: erro ao acompanhar o outro jogador: " .. tostring(errSg)) end
  pcall(CO.aux_tick, agora)                               -- v135
  pcall(CO.comp_nascer_tick, agora)
  if CO.conectado then                                         -- v124
    local okLv, errLv = pcall(CO.esp_lordes_vigia, agora, data)
    if not okLv then aviso_unico("lvig", "mundo unico: erro na vigia dos lordes: " .. tostring(errLv)) end
  end
  CO.vigiar_aceleracao(agora)                -- v42: todo tick (Ctrl+Espaco tem que ser pego na hora)
  pcall(CO.meu_estado_tick, agora)           -- v49: voltei ao mapa -> fim do meu encontro
  pcall(CO.outro_tick, agora)                -- v49: grupos parados pelo encontro do outro jogador continuam parados
  pcall(CO.evitar_encontro, agora)           -- v53: paro antes de chegar em quem esta ocupado (sem abrir/fechar tela)
  pcall(CO.restricao_tick, agora)            -- v58: o outro jogador me abordou: fico perto dele e ninguem me ataca
  local okPv, errPv = pcall(CO.pvp_tick, agora, data)   -- v71: resultado da batalha entre jogadores, prisao
  if not okPv and not CO.pvpErroLog then CO.pvpErroLog = true; log("batalha: erro no resultado/prisao: " .. tostring(errPv)) end
  pcall(CO.saque_tick, agora)                -- v115: tela de saque da vitoria conjunta
  local okVd, errVd = pcall(CO.vila_div_tick, agora)   -- v116: saque de vila em dupla
  if not okVd then aviso_unico("vdiv", "saque em dupla: erro: " .. tostring(errVd)) end
  local okGr, errGr = pcall(CO.grude_tick, agora)      -- v119: exercito de quem ajudou junto de quem saqueia
  if not okGr then aviso_unico("grude", "saque em dupla: erro no grude: " .. tostring(errGr)) end
  local okSc, errSc = pcall(CO.saque_cancelar_tick, agora)   -- v119: clicou no mapa durante o saque
  if not okSc then aviso_unico("sqcanc", "saque: erro na caixa de cancelar: " .. tostring(errSc)) end
  if CO.conectado and (ultimoStatus and (ultimoStatus.role == "host" or (CO.trocado and CO.e2 == "aplicado"))) then
    pcall(CO.relacoes_tick, agora)           -- v59: minhas relacoes pessoais seguem as do meu reino
    local okVa, errVa = pcall(CO.vas_tick, agora)      -- v122: vassalagem entre jogadores e marechal
    if not okVa then aviso_unico("vas", "vassalagem: erro: " .. tostring(errVa)) end
  end
  if not proximoAutoSave then proximoAutoSave = agora + INTERVALO_AUTOSAVE end
  if agora >= proximoAutoSave then
    proximoAutoSave = agora + INTERVALO_AUTOSAVE
    -- o cliente nao guarda o mundo (ele vem do host): so salva quem NAO esta conectado como cliente
    local papel = ultimoStatus and ultimoStatus.role
    if papel ~= "join" then
      autosave()
      return
    end
  end
  if agora - ultimoMundo < 200 then return end   -- ~5 vezes por segundo
  ultimoMundo = agora

  local st = ler_pares("coop_status.txt")
  if st.beat then ultimoStatus = st elseif ultimoStatus then st = ultimoStatus end
  local conectado = auxiliar_vivo(st) and st.peer == "1"
  -- v124: a 1a leitura depois de uma batalha/menu podia ser a de antes dela (velha): parecia queda da conexao e o mundo
  -- inteiro recomecava (grupo do outro jogador recriado, epoca 0). So vale como queda se durar
  if conectado then CO.quedaT = nil
  elseif CO.conectado and st.peer ~= "0" then
    if not CO.quedaT or agora - (CO.quedaUlt or agora) > 1000 then CO.quedaT = agora end
    CO.quedaUlt = agora
    if agora - CO.quedaT < 3000 then return end
  end
  CO.conectado = conectado
  if not conectado then
    -- v41: o PC2 perdeu o host por mais de 8 s (o jogo do host fechou): volta ao menu principal
    if CO.viuHost and CO.papel == "join" then
      CO.semConexaoT = CO.semConexaoT or agora
      if agora - CO.semConexaoT > 8000 then CO.sair("a conexao com o host caiu") end
    end
    pcall(CO.outro_liberar)                -- v49: solta quem estava parado pelo encontro dele
    if ghost then remover_fantasma() end
    pcall(CO.XJ.limpar)
    rel_reiniciar()
    replica_reiniciar()
    return
  end

  relLimpo, repLimpo = false, false        -- conectado: o proximo reinicio volta a valer
  CO.semConexaoT, CO.papel = nil, st.role
  relogio_amostra(agora, data)
  CO.vel_tick(agora, st.role)               -- v43: PC2 anda na velocidade de dia; o dono mede a velocidade por hora
  calcular_autoridade(agora, st.role)
  replica_tick(agora, st.role)

  -- 1) manda a posicao e o tamanho da minha party
  if constantes_ok() then
    game.party_get_position(0, game.const.p_main_party)
    local p = game.pos0
    local n = game.party_get_num_companions(0, game.const.p_main_party)
    local txt = string.format("pos|%.2f|%.2f|%d", p.o.x, p.o.y, n or 1)
    -- manda quando a posicao muda e, no minimo, a cada 500 ms (batimento do relogio)
    if txt ~= ultimoPos or (agora - ultimoEnvio) >= ((CO.prxN or 0) > 0 and relEstado ~= "parado" and 180 or 500) then
      ultimoPos = txt
      ultimoEnvio = agora
      CO.ultHB = CO.hb_montar(txt, agora, data, st.role)
      CO.hb_escrever()                                       -- v49/v58: + onde estou (cidade/dialogo/batalha) + evento
    end
  end

  -- 2) guarda a posicao recebida do outro jogador (o movimento suave e feito em suavizar)
  local t = ler("coop_in.txt")
  -- v41: o host saiu do mundo (voltou ao menu principal): o PC2 volta tambem
  if t and st.role == "join" and CO.viuHost and t ~= CO.fimIgnorar and t:match("^%d+|fim") then
    CO.sair("o host fechou o mundo")
    return
  end
  -- v94: nada de outro mundo entra neste. A ultima mensagem de uma sessao anterior (ainda no arquivo, ou reenviada
  -- pelo auxiliar ao reconectar) trazia o reino/feudos do outro jogador NAQUELE mundo, e o host aplicava aqui.
  if t and t == CO.inVelho then t = nil end
  if t then
    local pm, meu = tonumber(t:match("|mid|(%-?%d+)")), CO.mundo_id("join")
    if pm and pm > 0 and meu > 0 and pm ~= meu then
      if CO.midAvisado ~= pm then
        CO.midAvisado = pm
        log("mensagem do outro jogador de OUTRO mundo (" .. pm .. "; o meu e " .. meu .. "): ignorada")
      end
      t = nil
    end
  end
  if t and t ~= ultimoClkMsg then
    -- batimento do relogio do outro jogador (chega junto com a posicao)
    local cd, ct, ce = t:match("|clk|([%-%d%.]+)|([%-%d%.]+)|(%a+)")
    if ce then
      CO.viuHost = true                   -- o outro PC esta no mundo (so depois disso um "fim" vale)
      CO.peerData, CO.peerDataT = tonumber(cd), agora
      ultimoClkMsg = t
      peerEstado, peerTaxa = ce, tonumber(ct) or 0
      if ce == "andando" then peerUltimoAndando = agora end
      rep_hb_receber(t, agora, st.role)
      local okHb, errHb = pcall(CO.esp_hb_receber, t, agora, st.role)      -- v123
      if not okHb then aviso_unico("esph", "mundo unico: erro no batimento: " .. tostring(errHb)) end
    end
  end
  if t then
    local px, py, pn = t:match("^%d+|pos|([%-%d%.]+)|([%-%d%.]+)|?(%d*)")
    px, py, pn = tonumber(px), tonumber(py), tonumber(pn)
    if px and py then
      local nome = (st.role == "host") and TR("Jogador 2", "Player 2", "Oyuncu 2") or TR("Jogador 1 (Host)", "Player 1 (Host)", "Oyuncu 1 (Host)")
      if not fantasma_vivo() and CO.esp_fantasma_ok(agora, st.role, t:match("|est|(%a+)")) then    -- v123: no PC2, depois das copias
        pcall(CO.outro_liberar)
        ghost = criar_fantasma(nome, pn)
        atual = nil
        CO.ghAI, CO.ghMult, CO.ghBan, CO.ghTp = false, nil, nil, nil
      end
      if ghost then
        CO.ghPos = { x = px, y = py }                       -- v83: onde o outro jogador esta no mapa DELE
        alvo = { x = px, y = py }
        if not atual then atual = { x = px, y = py } end
        local tp = t:match("|tp|([^|]*)")                   -- v48: tropas de verdade do outro jogador
        if tp then
          if tp ~= CO.ghTp then
            CO.ghTp = tp
            tropasFantasma = nil
            local okTp, errTp = pcall(CO.fantasma_tropas, ghost, tp)
            if not okTp then log("party do outro jogador: erro nas tropas: " .. tostring(errTp)) end
          end
        elseif pn then
          ajustar_tropas(ghost, pn)
        end
        local nm = t:match("|nm|([^|]*)")                   -- v48: nome do personagem do outro jogador
        if nm and nm ~= "" and nm ~= ghostNome then
          pcall(game.party_set_name, ghost, nm)
          ghostNome = nm
          if game.const.trp_coop_outro_jogador then pcall(game.troop_set_name, game.const.trp_coop_outro_jogador, nm) end
          log("party do outro jogador agora se chama '" .. nm .. "'")
        end
        CO.outroEid = tonumber(t:match("|eid|(%-?%d+)"))                              -- v121
        local okGd, errGd = pcall(COOP_GADO.receber, t:match("|gd|([%d:,%-]*)"), agora, st.role)
        if not okGd then aviso_unico("gado", "gado do outro jogador: erro: " .. tostring(errGd)) end
        local okEs, errEs = pcall(CO.outro_estado, t:match("|est|([%a]+:[%-%d:]+)"))   -- v49: cidade/dialogo/batalha
        if not okEs then log("encontro do outro jogador: erro: " .. tostring(errEs)) end
        local okEv, errEv = pcall(CO.ev_mapa, t)                                       -- v58: duelo, ataque, doacao
        if not okEv then log("evento do outro jogador: erro: " .. tostring(errEv)) end
        local okVr, errVr = pcall(CO.vila_outro_receber, t:match("|vr|([^|]*)"))      -- v116: a vila que ele saqueia
        if not okVr then aviso_unico("vr", "vila do outro jogador: erro: " .. tostring(errVr)) end
        if t ~= CO.cacaMsg then                               -- v109: so mensagem nova (o arquivo fica igual entre batimentos)
          CO.cacaMsg = t
          local okCa, errCa = pcall(CO.caca_receber, t:match("|cac|([%d:,]*)"), agora)
          if okCa then okCa, errCa = pcall(CO.cap_receber, t:match("|cap|([%-%d:,;]*)"), agora) end      -- v125
          if okCa then okCa, errCa = pcall(CO.prx_receber, t:match("|prx|([%-%d:,;]*)"), agora) end
          if not okCa then log("perseguicao: erro: " .. tostring(errCa)) end
        end
        if CO.reinosOk and (st.role == "host" or CO.trocado) then                      -- v129: depois de saber quem ele e
          local okPv, errPv = pcall(CO.prov_receber, t)
          if not okPv then aviso_unico("prov", "diplomacia: erro ao receber: " .. tostring(errPv)) end
        end
        local rk = t:match("|rk|([^|]*)")                   -- v47: reino/feudos do outro jogador (quando muda)
        if rk and rk ~= CO.rkUlt and CO.reinosOk and (st.role == "host" or CO.trocado) then
          CO.rkUlt = rk
          local okK, nK = pcall(CO.rk_aplicar, rk)
          if not okK then log("reinos: erro ao aplicar o resumo do outro jogador: " .. tostring(nK)) end
        end
        local bn = tonumber(t:match("|ban|(%d+)"))         -- v44: bandeira do outro jogador
        if bn and bn ~= CO.ghBan then
          CO.ghBan = bn
          local okB, errB = pcall(game.party_set_banner_icon, ghost, bn)
          log("bandeira do outro jogador: icone " .. bn .. (okB and "" or (" (FALHOU: " .. tostring(errB) .. ")")))
        end
      end
    end
  end
end

-- ---------------------------------------------------------------------------------
-- v41: FIM DO MUNDO DO HOST
-- O menu principal (presentation game_start) chama coop_menu_principal ao abrir. Se o host acabou de sair de um
-- mundo, ele avisa o PC2 ("fim"); o PC2, ao receber (ou se perder o host por > 8 s), volta ao menu principal.
-- ---------------------------------------------------------------------------------
CO.fimIgnorar = ler("coop_in.txt")        -- mensagem velha de outra sessao nao conta
CO.evUlt = tostring(CO.fimIgnorar or ""):match("|ev|(%d+)|")      -- v69: nem um evento velho (ataque, duelo)

-- v42: NAO chama change_screen_quit daqui (de dentro do gatilho do mapa o jogo apagava o mundo no meio do quadro e
-- caia). Abre o menu "coop_host_saiu"; o botao dele faz o change_screen_quit, como o "Go back" do jogo nativo.
function CO.sair(motivo)
  if CO.saindo then return end
  CO.saindo = true
  CO.pc2_salvar()                                       -- v45: grava o estado do PC2 neste mundo antes de sair
  if perfilEstado == "aplicado" and CO.e2 == "aplicado" then pcall(salvar_perfil) end   -- e o ouro/itens no perfil
  log("o mundo do host acabou (" .. tostring(motivo) .. "): abrindo o menu de saida")
  local m = CO.menu("menu_coop_host_saiu")
  if m then
    local ok, err = pcall(game.jump_to_menu, m)
    if not ok then log("nao consegui abrir o menu de saida: " .. tostring(err)) end
  else
    pcall(game.display_message, TR("@O host fechou o mundo. Saia para o menu principal.", "@The host closed the world. Exit to the main menu.",
      "@Host d\195\188nyay\196\177 kapatt\196\177. Ana men\195\188ye \195\167\196\177k\196\177n."), 0xFFAA33)
  end
end

-- v42: Ctrl+Espaco (acelerar) desativado no coop: se o jogador acelerar, o mapa e interrompido por um menu
-- (menu = mundo parado). Vigia as teclas a cada tick e, de reserva, o ritmo medido do relogio.
function CO.vigiar_aceleracao(agora)
  if not CO.conectado or CO.saindo then return end
  local okS, sp = pcall(game.key_is_down, 57)                                -- espaco
  local okC1, c1 = pcall(game.key_is_down, 29)                               -- ctrl esquerdo
  local okC2, c2 = pcall(game.key_is_down, 157)                              -- ctrl direito
  local teclas = okS and sp == true and ((okC1 and c1 == true) or (okC2 and c2 == true))
  -- v44: as teclas valem SEMPRE (antes havia 1,5 s de folga depois do aviso: quem fechava o aviso ainda
  -- segurando Ctrl+Espaco acelerava nesse intervalo). A folga ficou so para o relogio rapido (reserva).
  if not teclas and not (relEstado == "rapido" and (CO.acelT or 0) <= agora) then return end   -- v123: restAte = alcancando o outro
  CO.acelT = agora + 1500
  local m = CO.menu("menu_coop_sem_acelerar")
  if (CO.acelLogT or 0) <= agora then
    CO.acelLogT = agora + 3000
    log("aceleracao do tempo bloqueada (" .. (teclas and "Ctrl+Espaco" or "relogio rapido") .. ")")
  end
  if m then pcall(game.jump_to_menu, m) end
end

-- ---------------------------------------------------------------------------------
-- v43: PC2 SEMPRE NA VELOCIDADE DE DIA (no lugar da recuperacao de hora da v42, que prendia o jogador)
-- O motor deixa os grupos mais lentos a noite. O modulo agora tem o gancho game_get_party_speed_multiplier, que
-- multiplica a velocidade do grupo do jogador pelo slot 906 dele (/100; 0 = normal). No PC2, o Lua poe ali o
-- quanto falta para a velocidade de dia na hora atual.
-- Quanto a noite reduz nao e documentado; entao e MEDIDO: o dono mede a velocidade dos lordes em cada hora do dia
-- (centenas de amostras), compara com o meio-dia e guarda em lua\coop_velocidade.txt (vale para as proximas sessoes).
-- ---------------------------------------------------------------------------------
CO.VEL_SLOT = 906
CO.VEL_ARQ = "coop_velocidade.txt"
CO.vb = {}                                -- hora -> { s = soma das velocidades, n = amostras }
CO.vpos = {}                              -- grupo -> { x, y, d }: ultima posicao lida (para medir)
CO.hora, CO.horaT, CO.velT, CO.velSlot = nil, -100000, 0, nil
do
  local txt = ler(CO.VEL_ARQ)
  if txt then
    for h, s, n in txt:gmatch("h(%d+)=([%d%.]+),(%d+)") do CO.vb[tonumber(h)] = { s = tonumber(s), n = tonumber(n) } end
  end
end

-- dono: uma amostra de velocidade de um lorde solto no mapa (unidades do mapa por hora de jogo)
function CO.vel_amostra(id, qx, qy)
  local d = tonumber(ultimaData)
  if not d or not CO.hora then return end
  local p = CO.vpos[id]
  CO.vpos[id] = { qx, qy, d }
  if not p then return end
  local dt = d - p[3]
  if dt < 0.05 or dt > 1.0 then return end           -- pouco tempo (impreciso) ou buraco (pausa/menu)
  local dx, dy = (qx - p[1]) / 100, (qy - p[2]) / 100
  local v = math.sqrt(dx * dx + dy * dy) / dt
  if v < 0.2 or v > 30 then return end               -- parado ou teleporte
  local b = CO.vb[CO.hora] or { s = 0, n = 0 }
  b.s, b.n = b.s + v, b.n + 1
  if b.n > 4000 then b.s, b.n = b.s / 2, b.n / 2 end -- media movel: o terreno/estacao muda
  CO.vb[CO.hora] = b
end

-- velocidade relativa da hora h (1 = igual ao meio-dia); nil = ainda sem dados suficientes
function CO.vel_razao(h)
  local soma, cont = 0, 0
  for hh = 10, 15 do
    local b = CO.vb[hh]
    if b and b.n >= 50 then soma, cont = soma + b.s / b.n, cont + 1 end
  end
  local b = CO.vb[h]
  if cont == 0 or not b or b.n < 50 then return nil end
  return (b.s / b.n) / (soma / cont)
end

function CO.vel_tick(agora, papel)
  if agora - CO.horaT >= 1000 then
    CO.horaT = agora
    local ok, h = pcall(game.store_time_of_day, 0)
    if ok and type(h) == "number" then CO.hora = h end
    -- PC2: compensa a noite (so a party do jogador; os NPCs seguem o dono)
    local mult = 0
    if papel == "join" and CO.hora then
      -- v44: medido nos testes de 23/11: das 20h as 3h os grupos andam ~0,61 do dia; o resto do dia ~1 (o que
      -- aparecia de dia, x1.05, era ruido de terreno). So compensa a noite; sem medicao, usa o valor dos testes.
      local h = CO.hora
      if h >= 20 or h <= 3 then
        local r = CO.vel_razao(h)
        if not r or r > 0.8 then r = 0.61 end
        mult = math.min(250, math.floor(100 / r + 0.5))
      end
    end
    if mult ~= CO.velSlot then
      CO.velSlot = mult
      pcall(game.party_set_slot, game.const.p_main_party, CO.VEL_SLOT, mult)
      if mult > 0 then log(string.format("velocidade: %dh e noite aqui; minha party anda x%.2f (como de dia)", CO.hora, mult / 100)) end
    end
  end
  if agora - CO.velT >= 60000 then                      -- grava o que aprendeu e mostra no log
    CO.velT = agora
    local L, R = {}, {}
    for h = 0, 23 do
      local b = CO.vb[h]
      if b then L[#L + 1] = string.format("h%d=%.3f,%d", h, b.s, math.floor(b.n)) end
      local r = CO.vel_razao(h)
      R[#R + 1] = r and string.format("%d:%.2f", h, r) or (h .. ":?")
    end
    if #L > 0 then
      escrever(CO.VEL_ARQ, table.concat(L, "\r\n") .. "\r\n")
      log("velocidade por hora (1 = meio-dia): " .. table.concat(R, " "))
    end
  end
end

-- ---------------------------------------------------------------------------------
-- v43: ESTADO DO PC2 (posicao, ouro, inventario/equipamento, tropas, prisioneiros)
-- O PC2 entra com o save do host, entao herdava o lugar, o ouro, os itens e as tropas do PC1. Agora o PC2 guarda o
-- dele em lua\coop_pc2_estado.txt (no PC2) a cada 10 s e ao sair, e restaura ao entrar (depois do perfil).
-- Primeira vez (sem arquivo): tira as tropas/prisioneiros do PC1 e poe CO.OURO_INICIAL de ouro.
-- ---------------------------------------------------------------------------------
CO.E2_ARQ = "coop_pc2_estado.txt"
CO.BAN_SLOT = 13                          -- slot_troop_banner_scene_prop (module_constants.py)

-- v45: definida ANTES de quem usa (na v44 ficava depois: a bandeira dava erro e a restauracao do PC2 falhava no fim)
local function co_num(v) local n = tonumber(v); return n and math.floor(n) or nil end

-- v44: bandeira escolhida (prop de cena spr_banner_*) -> icone de bandeira do mapa (icon_banner_*); 0 = sem bandeira
-- spr_banner_a = 243 (ID_scene_props.py, nao copiado para msfiles), icon_banner_01 = 46 (ID_map_icons.py)
function CO.bandeira_icone(prop)
  local pa, ia = game.const.spr_banner_a or 243, game.const.icon_banner_01 or 46
  prop = co_num(prop)
  if not prop or prop < pa or prop > pa + 141 then return 0 end
  return prop - pa + ia
end

-- icone da minha bandeira (lido 1x por segundo; vai junto com a minha posicao)
function CO.minha_bandeira(agora)
  if agora - (CO.banT or -100000) >= 1000 then
    CO.banT = agora
    local ok, v = pcall(game.troop_get_slot, 0, game.const.trp_player, CO.BAN_SLOT)
    CO.banIcone = ok and CO.bandeira_icone(v) or 0
  end
  return CO.banIcone or 0
end

-- v44: a party do outro jogador ANDA (animacao do cavaleiro) quando o meu relogio esta andando: a IA leva ela ate a
-- ultima posicao recebida, mais rapida quanto mais longe estiver (slot 906, ver game_get_party_speed_multiplier).
-- Relogio parado (nada anda aqui): devolve false e ela desliza como antes (suavizar).
CO.GH_SALTO = 2.0                         -- longe disso (viagem rapida, carregou o jogo...): vai direto
function CO.fantasma_andar(agora)
  if not (ghost and alvo and atual) or not fantasma_vivo() then CO.ghAI = false; return false end
  if CO.outro then return true end          -- v49: em cidade/dialogo/batalha: parada (nem anda nem desliza)
  local c = game.const
  local okP = pcall(game.party_get_position, 0, ghost)
  if okP then atual.x, atual.y = game.pos0.o.x, game.pos0.o.y end
  if relEstado ~= "andando" or not okP then
    if CO.ghAI then
      CO.ghAI, CO.ghMult = false, 0
      pcall(game.party_set_ai_behavior, ghost, c.ai_bhvr_hold or 0)
      pcall(game.party_set_slot, ghost, CO.VEL_SLOT, 0)
    end
    return false
  end
  local dx, dy = alvo.x - atual.x, alvo.y - atual.y
  local d = math.sqrt(dx * dx + dy * dy)
  if d > CO.GH_SALTO then
    pcall(game.party_set_position, ghost, game.pos.new({ o = vector3.new({ x = alvo.x, y = alvo.y, z = 0 }) }))
    atual.x, atual.y, d = alvo.x, alvo.y, 0
  end
  -- alvo novo da IA quando o ponto mudou ou a cada 1 s (scripts do jogo podem mexer na IA)
  local ax, ay = CO.ghAX or 1e9, CO.ghAY or 1e9
  if not CO.ghAI or (alvo.x - ax) ^ 2 + (alvo.y - ay) ^ 2 > 0.0004 or agora - (CO.ghT or 0) > 1000 then
    CO.ghAI, CO.ghT, CO.ghAX, CO.ghAY = true, agora, alvo.x, alvo.y
    pcall(game.party_set_ai_behavior, ghost, c.ai_bhvr_travel_to_point or 6)
    pcall(game.party_set_ai_target_position, ghost, game.pos.new({ o = vector3.new({ x = alvo.x, y = alvo.y, z = 0 }) }))
  end
  -- velocidade: quanto mais longe, mais rapido (ate 3,5x); o grupo-fantasma e de infantaria e o jogador vai a cavalo
  local mult = math.floor(math.max(100, math.min(350, 100 + d * 300)) + 0.5)
  if mult ~= CO.ghMult then
    CO.ghMult = mult
    pcall(game.party_set_slot, ghost, CO.VEL_SLOT, mult)
  end
  return true
end
-- ---------------------------------------------------------------------------------
-- v45: ESTADO DO PC2 DIVIDIDO EM DOIS
--  * PERSONAGEM (coop_perfil.txt, o arquivo do criador de personagem; vale em qualquer mundo):
--      ouro, inventario/equipamento e bandeira. Personagem novo: kit inicial da origem (kit_ouro/kit_itens/kit_fama,
--      escritos pelo coop_criar_personagem.py), como no jogo nativo.
--  * MUNDO (lua\coop_pc2_mundo_<id>.txt, um por mundo do host): posicao, tropas (com experiencia), prisioneiros,
--      moral, companheiros, posicao politica (reino, vassalo/mercenario, honra, direito ao trono, relacao do jogador com
--      cada reino), casamento/noivado, fama e relacao com cada lorde/dama/companheiro.
--      Primeira vez num mundo: tudo neutro (sem reino, sem tropas, relacoes 0, solteiro).
--  O id do mundo fica num slot da party do jogador no save do host (o host sorteia uma vez).
-- ---------------------------------------------------------------------------------
CO.OURO_INICIAL = 100
CO.e2, CO.e2T, CO.e2Erro = "esperando", 0, false
CO.MUNDO_SLOT = 907
CO.TROCADO_SLOT = 912         -- v72: 1 = mundo ja trocado para o PC2 (so no jogo do PC2; o host nunca grava isso)
CO.CONG_SLOT = 914            -- v119d: 914 = IA do grupo congelado + 1, 915 = alvo + 2 (0 = nao congelado); vai no save

-- id do mundo (host: cria se ainda nao tiver; PC2: so le)
function CO.mundo_id(papel)
  local mp = game.const.p_main_party
  local ok, v = pcall(game.party_get_slot, 0, mp, CO.MUNDO_SLOT)
  v = ok and co_num(v) or 0
  if v <= 0 and papel == "host" then
    math.randomseed(math.floor(getTime()) % 1000003)
    v = math.random(1000, 2000000000)
    pcall(game.party_set_slot, mp, CO.MUNDO_SLOT, v)
    log("mundo: este mundo ganhou o id " .. v .. " (fica no save; o PC2 guarda o estado dele por mundo)")
  end
  return v
end

-- v93: PERSONAGEM DO PC2 POR MUNDO (como um serial). So o PC2 (join) chama isto; o host nunca vincula nada.
--  coop_perfil.txt            = personagem recem-criado no criador ("livre") ou ja usado ("vinculado=<id>")
--  coop_perfil_m<id>.txt      = o personagem que pertence ao mundo <id> (e onde o progresso e gravado)
--  coop_perfil_id_<pid>.txt   = copia de um personagem no momento do vinculo (para migrar mundos antigos)
-- Devolve (arquivo, motivo) ou (nil, "sem_id" | "sem_personagem" | "erro ...").
-- v109: CHAVE E PORTA. A chave e o personagem criado no criador: coop_perfil.txt (o ultimo criado) e
-- coop_perfil_id_<pid>.txt (guardada no vinculo). A porta e o mundo: coop_perfil_m<id>.txt diz qual chave (id=) a
-- abre. Com a chave na pasta, a porta abre sempre. Sem ela (o PC2 apagou os arquivos de perfil), a porta ganha uma
-- tranca nova: o personagem antigo deste mundo e zerado e o proximo personagem livre do criador vira o deste mundo
-- (o estado do mundo, coop_pc2_mundo_<id>.txt, ja e por personagem: o novo comeca do zero). O host nunca passa aqui.
function CO.tem_chave(pid)
  if not pid or pid == "" then return false end
  if ler_pares("coop_perfil_id_" .. tostring(pid) .. ".txt").versao then return true end
  local livre = ler_pares(PERFIL_ARQ)
  return livre.versao ~= nil and livre.id == pid
end

function coop_perfil_escolher()
  if not (ultimoStatus and ultimoStatus.role == "join") then return nil, "host" end   -- v109: o host usa o proprio personagem
  local mid = CO.mundo_id("join")
  if not mid or mid <= 0 then return nil, "sem_id" end
  local arqM = "coop_perfil_m" .. tostring(mid) .. ".txt"
  local porta = ler_pares(arqM)
  if porta.versao then
    if CO.tem_chave(porta.id) then return arqM, "vinculado" end
    log("perfil: a chave do personagem do mundo " .. tostring(mid) .. " (id " .. tostring(porta.id) ..
        ") nao esta mais na pasta: porta trancada de novo, este mundo espera um personagem novo")
    escrever(arqM, "")                            -- zerado, nunca removido
  end
  local function sem_vinculo(txt)               -- o texto do personagem sem as linhas de vinculo, com mundo=<id>
    local L = {}
    for linha in (txt or ""):gmatch("[^\r\n]+") do
      if not linha:match("^vinculado=") and not linha:match("^mundo=") then L[#L + 1] = linha end
    end
    L[#L + 1] = "mundo=" .. tostring(mid)
    return table.concat(L, "\r\n") .. "\r\n"
  end
  local function vincular(txt, de)
    escrever(arqM, sem_vinculo(txt))
    if not ler_pares(arqM).versao then return nil, "erro: nao consegui gravar " .. arqM end
    log("perfil: personagem vinculado ao mundo " .. tostring(mid) .. " (" .. de .. ") -> " .. arqM)
    return arqM, "vinculado agora"
  end
  local livreTxt = ler(PERFIL_ARQ)
  local livre = ler_pares(PERFIL_ARQ)
  -- mundo jogado numa versao antiga (o estado do mundo diz qual personagem jogava nele): usa esse personagem
  local w = ler_pares("coop_pc2_mundo_" .. tostring(mid) .. ".txt")
  if w.versao and w.perfil and w.perfil ~= "" then
    if livre.versao and livre.id == w.perfil then
      local arq, mot = vincular(livreTxt, "personagem antigo que ja jogava neste mundo")
      if arq then
        escrever("coop_perfil_id_" .. tostring(livre.id) .. ".txt", sem_vinculo(livreTxt))
        if not livre.vinculado then escrever(PERFIL_ARQ, livreTxt:gsub("[\r\n]*$", "") .. "\r\nvinculado=" .. tostring(mid) .. "\r\n") end
      end
      return arq, mot
    end
    local arqId = "coop_perfil_id_" .. tostring(w.perfil) .. ".txt"
    local copia = ler(arqId)
    if copia and ler_pares(arqId).versao then return vincular(copia, "copia de " .. arqId) end
  end
  -- personagem novo, ainda livre: passa a ser deste mundo para sempre
  if livre.versao and not livre.vinculado then
    local arq, mot = vincular(livreTxt, "personagem novo do criador")
    if arq then
      escrever("coop_perfil_id_" .. tostring(livre.id) .. ".txt", sem_vinculo(livreTxt))
      escrever(PERFIL_ARQ, livreTxt:gsub("[\r\n]*$", "") .. "\r\nvinculado=" .. tostring(mid) .. "\r\n")
    end
    return arq, mot
  end
  return nil, "sem_personagem"
end

-- ---------- personagem: ouro, inventario, bandeira ----------
function CO.ouro_ler()
  local okG, ouro = pcall(game.store_troop_gold, 0, game.const.trp_player)
  if not (okG and type(ouro) == "number") then error("ouro ilegivel") end
  return co_num(ouro)
end

function CO.inv_texto()
  local t = game.const.trp_player
  local okC, cap = pcall(game.troop_get_inventory_capacity, 0, t)
  if not (okC and type(cap) == "number" and cap > 0) then error("inventario ilegivel") end
  local I = {}
  for i = 0, cap - 1 do
    local _, it = pcall(game.troop_get_inventory_slot, 0, t, i)
    it = co_num(it)
    if it and it >= 0 then
      local _, mod = pcall(game.troop_get_inventory_slot_modifier, 0, t, i)
      local _, qtd = pcall(game.troop_inventory_slot_get_item_amount, 0, t, i)
      I[#I + 1] = string.format("%d:%d:%d:%d", i, it, math.max(0, co_num(mod) or 0), math.max(0, co_num(qtd) or 0))
    end
  end
  return table.concat(I, ";")
end

function CO.inv_aplicar(inv)
  local t = game.const.trp_player
  local okC, cap = pcall(game.troop_get_inventory_capacity, 0, t)
  if not (okC and type(cap) == "number" and cap > 0) then error("inventario ilegivel") end
  local quer = {}
  for ent in ((inv or "") .. ";"):gmatch("([^;]*);") do
    local si, sit, smod, sq = ent:match("^(%d+):(%-?%d+):(%-?%d+):(%-?%d+)$")
    if si and tonumber(sit) >= 0 then quer[tonumber(si)] = { tonumber(sit), math.max(0, tonumber(smod)), tonumber(sq) } end
  end
  for i = 0, cap - 1 do
    local q = quer[i]
    pcall(game.troop_set_inventory_slot, t, i, q and q[1] or -1)
    if q then
      pcall(game.troop_set_inventory_slot_modifier, t, i, q[2])
      if q[3] > 0 then pcall(game.troop_inventory_slot_set_item_amount, t, i, q[3]) end
    end
  end
end

function CO.pc2_ouro(alvo)
  local t = game.const.trp_player
  local _, ouro = pcall(game.store_troop_gold, 0, t)
  ouro = co_num(ouro) or 0
  if alvo > ouro then pcall(game.troop_add_gold, t, alvo - ouro)
  elseif alvo < ouro then pcall(game.troop_remove_gold, t, ouro - alvo) end
end

function CO.bandeira_aplicar(ban)
  ban = co_num(ban)
  if not ban then return end
  pcall(game.troop_set_slot, game.const.trp_player, CO.BAN_SLOT, ban)
  pcall(game.party_set_banner_icon, game.const.p_main_party, CO.bandeira_icone(ban))
end

-- kit inicial da origem: kit_itens=itm_x:imod_y;itm_z:;...  (nomes; ids lidos de msfiles/ID_items.py)
function CO.kit_aplicar(p)
  CO.inv_aplicar("")                                    -- comeca sem nada (nada do PC1)
  local t = game.const.trp_player
  local n, faltam = 0, {}
  for ent in ((p.kit_itens or "") .. ";"):gmatch("([^;]*);") do
    local nome, mod = ent:match("^([%w_]+):?([%w_]*)$")
    if nome then
      local it = CO.id("ID_items.py", nome)
      local md = (mod ~= "" and CO.id("header_item_modifiers.py", mod)) or 0
      if it and pcall(game.troop_add_item, t, it, md) then n = n + 1 else faltam[#faltam + 1] = nome end
    end
  end
  pcall(game.troop_equip_items, t)
  CO.pc2_ouro(co_num(p.kit_ouro) or CO.OURO_INICIAL)
  return n, faltam
end

-- linhas do personagem que vao para o coop_perfil.txt (chamada pelo salvamento do perfil)
perfilExtra = function(base)
  if CO.e2 ~= "aplicado" then                           -- ainda nao restaurado: mantem o que ja esta no arquivo
    local L = {}
    for _, k in ipairs({ "kit_ouro", "kit_itens", "kit_fama", "kit_honra", "kit_cidade", "ouro", "inv", "bandeira" }) do
      if base[k] then L[#L + 1] = k .. "=" .. base[k] end
    end
    return L
  end
  local ok, L = pcall(function()
    local R = { "ouro=" .. CO.ouro_ler(), "inv=" .. CO.inv_texto() }
    local _, ban = pcall(game.troop_get_slot, 0, game.const.trp_player, CO.BAN_SLOT)
    if co_num(ban) then R[#R + 1] = "bandeira=" .. co_num(ban) end
    return R
  end)
  if ok then CO.perfilExtraUlt = L; return L end
  return CO.perfilExtraUlt or {}                        -- leitura falhou: repete a ultima boa (nunca apaga os itens)
end

-- ---------------------------------------------------------------------------------
-- v136: PERSONAGEM DO PC2 CRIADO DENTRO DO JOGO
-- Sem personagem para este mundo, o mapa abre mnu_coop_pc2_inicio: perguntas do jogo base (os mesmos bonus, itens e
-- bandeira de nobre), nome e pontos na tela de habilidades e a cidade inicial. O resultado e o mesmo arquivo do criador
-- externo (coop_perfil.txt "livre"), que coop_perfil_escolher vincula a este mundo. Nada e gravado antes do fim: quem
-- sair no meio comeca de novo.
-- ---------------------------------------------------------------------------------
function CO.criar_abrir(agora)
  if PERFIL_MOTIVO ~= "sem_personagem" or CO.saindo then return false end
  local m = CO.menu("menu_coop_pc2_inicio")
  if not (m and CO.id("ID_presentations.py", "prsnt_coop_habilidades")) then return false end     -- msfiles antigos: fica o aviso do launcher
  if not CO.carrega then return false end                                    -- 1o fica parado e escondido do outro jogador
  if agora < (CO.criarT or 0) then return true end
  CO.criarT = agora + 2000
  local ok, err = pcall(game.jump_to_menu, m)
  log("perfil: sem personagem neste mundo: abrindo a criacao dentro do jogo" .. (ok and "" or (" FALHOU: " .. tostring(err))))
  return ok
end

-- antes dos bonus das respostas: nada do personagem do host (atributos e habilidades: script_coop_reset_player)
function coop_criar_zerar()
  local ok, err = pcall(function()
    local t = game.const.trp_player
    CO.inv_aplicar("")
    CO.pc2_ouro(0)
    game.troop_set_attribute_points(t, 4)                       -- iguais aos do jogo base e aos do criador externo
    game.troop_set_skill_points(t, 5)
    game.troop_set_proficiency_points(t, 10)
    game.troop_set_slot(t, CO.BAN_SLOT, 0)
    for alt = 0, 1 do pcall(game.troop_set_face_keys, t, PF_FACE_PADRAO, alt) end
    game.troop_set_name(t, "")                                  -- vazio: a tela pede o nome, como num jogo novo
  end)
  if not ok then log("perfil: criacao: erro ao limpar: " .. tostring(err)) end
end

-- nome do personagem sem os sinais que o jogo e os arquivos do coop usam; "" = sem nome
function CO.criar_nome()
  game.str_store_troop_name(5, game.const.trp_player)
  local n = tostring(game.s5 or ""):gsub("[%c|;=:{}@%^~<>\"\\/]", ""):gsub("^%s+", ""):gsub("%s+$", "")
  if #n > 28 then n = n:sub(1, 28):gsub("[\192-\255][\128-\191]*$", "") end   -- nao corta uma letra com acento
  return n
end

function coop_criar_pronto()
  local ok, n = pcall(CO.criar_nome)
  game.reg0 = (ok and n ~= "") and 1 or 0
end

function coop_criar_fim()
  local cidade = co_num(game.reg0)
  local ok, err = pcall(function()
    local t = game.const.trp_player
    local nome = CO.criar_nome()
    if nome == "" then nome = TR("Jogador 2", "Player 2", "Oyuncu 2") end      -- o menu ja exige o nome; so por garantia
    game.troop_set_name(t, nome)
    pcall(game.troop_equip_items, t)
    local _, fama = pcall(game.troop_get_slot, 0, t, 7)
    local _, ban = pcall(game.troop_get_slot, 0, t, CO.BAN_SLOT)
    local pol = CO.politica_ler()
    local base = { id = string.format("%d%04d", os.time(), math.random(0, 9999)), nome = nome,
      sexo = (game.troop_get_type(0, t) == 1) and "f" or "m", origem = "criado no jogo",
      ouro = CO.ouro_ler(), inv = CO.inv_texto(), bandeira = co_num(ban) or 0,
      kit_fama = co_num(fama) or 0, kit_honra = co_num(pol[3]) or 0, kit_cidade = cidade }
    -- o personagem anterior (criador externo, outro mundo) nunca perde a chave: guarda a copia dela antes de trocar
    local ant = ler_pares(PERFIL_ARQ)
    if ant.versao and ant.id and ant.id ~= "" then
      local arqAnt = "coop_perfil_id_" .. ant.id .. ".txt"
      if not ler_pares(arqAnt).versao then
        escrever(arqAnt, ler(PERFIL_ARQ))
        if not ler_pares(arqAnt).versao then error("nao consegui guardar a chave do personagem anterior") end
        log("perfil: chave do personagem anterior guardada em " .. arqAnt)
      end
    end
    escrever(PERFIL_ARQ, coletar_texto(base))
    if ler_pares(PERFIL_ARQ).id ~= base.id then error("nao consegui gravar " .. PERFIL_ARQ) end
    local arq, motivo = coop_perfil_escolher()                  -- vincula a este mundo ja
    log("perfil: personagem '" .. nome .. "' criado dentro do jogo (cidade " .. tostring(cidade) .. ") -> " ..
        tostring(arq or motivo))
  end)
  if not ok then log("perfil: criacao: erro ao gravar o personagem: " .. tostring(err)) end
  PERFIL_RETRY_T = 0                                            -- o proximo tick do mapa aplica
  CO.criarT = getTime() + 3000
end

-- ---------- mundo ----------
function CO.politica_ler()
  local sc = CO.script("script_coop_politica_ler")
  if not (sc and pcall(game.call_script, sc)) then return nil end
  return { game.reg0, game.reg1, game.reg2, game.reg3, game.reg4, game.reg5 }
end

function CO.faixas()
  local c = game.const
  return {
    reinoIni = (c.fac_player_supporters_faction or 14) + 1, reinoFim = (c.fac_kingdoms_end or 21) - 1,
    heroiIni = c.trp_npc1 or 194, heroiFim = (c.trp_heroes_end or 463) - 1,
    compFim = (c.trp_kingdom_1_lord or (c.trp_npc1 or 194) + 16) - 1,
    damaIni = c.trp_knight_1_1_wife or 342,
  }
end

function CO.mundo_coletar()
  local c = game.const
  local t, mp, F = c.trp_player, c.p_main_party, CO.faixas()
  local L = { "versao=2", "perfil=" .. tostring(perfilBase and perfilBase.id or "") }
  if not pcall(game.party_get_position, 0, mp) then error("posicao ilegivel") end
  L[#L + 1] = string.format("pos=%.3f,%.3f", game.pos0.o.x, game.pos0.o.y)
  local T, P = {}, {}
  local _, ns = pcall(game.party_get_num_companion_stacks, 0, mp)
  for s = 0, (co_num(ns) or 0) - 1 do
    local _, tr = pcall(game.party_stack_get_troop_id, 0, mp, s)
    local _, sz = pcall(game.party_stack_get_size, 0, mp, s)
    local _, fe = pcall(game.party_stack_get_num_wounded, 0, mp, s)
    local okX, xp = pcall(game.party_stack_get_experience, 0, mp, s)
    if co_num(tr) and tr ~= t and (co_num(sz) or 0) > 0 then
      T[#T + 1] = string.format("%d:%d:%d:%d", tr, co_num(sz), math.max(0, co_num(fe) or 0), okX and math.max(0, co_num(xp) or 0) or 0)
    end
  end
  local _, np = pcall(game.party_get_num_prisoner_stacks, 0, mp)
  for s = 0, (co_num(np) or 0) - 1 do
    local _, tr = pcall(game.party_prisoner_stack_get_troop_id, 0, mp, s)
    local _, sz = pcall(game.party_prisoner_stack_get_size, 0, mp, s)
    if co_num(tr) and (co_num(sz) or 0) > 0 then P[#P + 1] = tr .. ":" .. co_num(sz) end
  end
  L[#L + 1] = "tropas=" .. table.concat(T, ";")
  L[#L + 1] = "presos=" .. table.concat(P, ";")
  local okM, mo = pcall(game.party_get_morale, 0, mp)
  if okM and co_num(mo) then L[#L + 1] = "moral=" .. co_num(mo) end
  local pol = CO.politica_ler()
  if pol then L[#L + 1] = "politica=" .. table.concat({ co_num(pol[1]) or 0, co_num(pol[2]) or 0, co_num(pol[3]) or 0,
                                                     co_num(pol[4]) or 0, co_num(pol[5]) or 0, co_num(pol[6]) or 0 }, ",") end
  local RF = {}
  for f = F.reinoIni, F.reinoFim do
    local ok, v = pcall(game.store_relation, 0, c.fac_player_faction, f)
    if ok and co_num(v) then RF[#RF + 1] = f .. ":" .. co_num(v) end
  end
  L[#L + 1] = "relreinos=" .. table.concat(RF, ";")
  L[#L + 1] = "dipl=" .. CO.dipl_texto()                            -- v133
  for _, k in ipairs({ { "conjuge", 30 }, { "noivo", 34 }, { "fama", 7 } }) do
    local ok, v = pcall(game.troop_get_slot, 0, t, k[2])
    if ok and co_num(v) then L[#L + 1] = k[1] .. "=" .. co_num(v) end
  end
  local RH = {}
  for h = F.heroiIni, F.heroiFim do
    local ok, v = pcall(game.troop_get_slot, 0, h, 22)                 -- slot_troop_player_relation
    if ok and co_num(v) and co_num(v) ~= 0 then RH[#RH + 1] = h .. ":" .. co_num(v) end
  end
  L[#L + 1] = "relacoes=" .. table.concat(RH, ";")
  local okMs, ML = pcall(CO.missoes_linhas)                         -- v47: missoes do PC2 (diario)
  if okMs then for _, linha in ipairs(ML) do L[#L + 1] = linha end end
  return table.concat(L, "\r\n") .. "\r\n", #T, #P
end

-- tira da party do jogador todas as tropas (menos ele mesmo) e todos os prisioneiros
function CO.pc2_limpar_party()
  local c = game.const
  local t, mp = c.trp_player, c.p_main_party
  local tirar = {}
  local _, ns = pcall(game.party_get_num_companion_stacks, 0, mp)
  for s = 0, (co_num(ns) or 0) - 1 do
    local _, tr = pcall(game.party_stack_get_troop_id, 0, mp, s)
    local _, sz = pcall(game.party_stack_get_size, 0, mp, s)
    if co_num(tr) and tr ~= t then tirar[#tirar + 1] = { tr, co_num(sz) or 0 } end
  end
  for _, x in ipairs(tirar) do pcall(game.party_remove_members, mp, x[1], x[2]) end
  tirar = {}
  local _, np = pcall(game.party_get_num_prisoner_stacks, 0, mp)
  for s = 0, (co_num(np) or 0) - 1 do
    local _, tr = pcall(game.party_prisoner_stack_get_troop_id, 0, mp, s)
    local _, sz = pcall(game.party_prisoner_stack_get_size, 0, mp, s)
    if co_num(tr) then tirar[#tirar + 1] = { tr, co_num(sz) or 0 } end
  end
  for _, x in ipairs(tirar) do pcall(game.party_remove_prisoners, mp, x[1], x[2]) end
end

-- aplica o estado do mundo; chave que falta = valor neutro (primeira vez neste mundo)
function CO.mundo_aplicar(w, perfil)
  local c = game.const
  local t, mp, F = c.trp_player, c.p_main_party, CO.faixas()
  local x, y = (w.pos or ""):match("^([%-%d%.]+),([%-%d%.]+)$")
  if x then game.party_set_position(mp, game.pos.new({ o = vector3.new({ x = tonumber(x), y = tonumber(y), z = 0 }) })) end
  -- tropas e companheiros
  CO.pc2_limpar_party()
  local comps = {}
  for ent in ((w.tropas or "") .. ";"):gmatch("([^;]*);") do
    local str, ssz, sfe, sxp = ent:match("^(%d+):(%d+):(%d+):?(%d*)$")
    if str then
      local tr, sz, fe, xp = tonumber(str), tonumber(ssz), tonumber(sfe), tonumber(sxp) or 0
      pcall(game.party_add_members, mp, tr, sz)
      if fe > 0 then pcall(game.party_wound_members, mp, tr, fe) end
      if xp > 0 then
        local _, ns = pcall(game.party_get_num_companion_stacks, 0, mp)
        for s = 0, (co_num(ns) or 0) - 1 do
          local _, id = pcall(game.party_stack_get_troop_id, 0, mp, s)
          if id == tr then pcall(game.party_add_xp_to_stack, mp, s, xp); break end
        end
      end
      if tr >= F.heroiIni and tr <= F.compFim then comps[#comps + 1] = tr end
    end
  end
  for _, h in ipairs(comps) do                               -- companheiro: "a servico do jogador" (sai da taverna aqui)
    pcall(game.troop_set_slot, h, 2, 5)                      -- slot_troop_occupation = slto_player_companion
    pcall(game.troop_set_slot, h, 12, -1)                    -- slot_troop_cur_center
  end
  for ent in ((w.presos or "") .. ";"):gmatch("([^;]*);") do
    local str, ssz = ent:match("^(%d+):(%d+)$")
    if str then pcall(game.party_add_prisoners, mp, tonumber(str), tonumber(ssz)) end
  end
  if co_num(w.moral) then pcall(game.party_set_morale, mp, co_num(w.moral)) end
  -- politica: reino, homenagem, honra, direito ao trono, renovacao de mercenario, juramento renunciado
  local pol = {}
  for v in (w.politica or ""):gmatch("(%-?%d+)") do pol[#pol + 1] = tonumber(v) end
  if #pol < 6 then pol = { 0, 0, co_num(perfil.kit_honra) or 0, 0, 0, 0 } end
  -- v58: reino e homenagem valem o que o MUNDO diz (o arquivo pode ser antigo: rei/vassalo tem que ser reconhecido)
  if CO.pc2Pol then
    if pol[1] ~= CO.pc2Pol.reino then
      log("estado do PC2: reino do arquivo (" .. tostring(pol[1]) .. ") trocado pelo do mundo (" .. CO.pc2Pol.reino .. ")")
    end
    pol[1], pol[2] = CO.pc2Pol.reino, CO.pc2Pol.hom
  end
  local sc = CO.script("script_coop_politica_gravar")
  if not (sc and pcall(game.call_script, sc, pol[1], pol[2], pol[3], pol[4], pol[5], pol[6])) then
    log("estado do PC2: sem o script coop_politica_gravar (recompile o modulo e copie msfiles\\ID_scripts.py)")
  end
  local rf = {}
  for sf, sv in (w.relreinos or ""):gmatch("(%d+):(%-?%d+)") do rf[tonumber(sf)] = tonumber(sv) end
  for f = F.reinoIni, F.reinoFim do pcall(game.set_relation, c.fac_player_faction, f, rf[f] or 0) end
  -- v58: com reino, as minhas relacoes pessoais com os reinos seguem as do reino (ver CO.relacoes_do_reino)
  CO.relacoes_do_reino(pol[1])
  CO.dipl_aplicar(w.dipl)                                           -- v133
  -- casamento/noivado (do lado das damas tambem: no save do host elas podem estar casadas com o PC1)
  local conj, noivo = co_num(w.conjuge) or -1, co_num(w.noivo) or -1
  pcall(game.troop_set_slot, t, 30, conj)
  pcall(game.troop_set_slot, t, 34, noivo)
  for h = F.heroiIni, F.heroiFim do
    for _, s in ipairs({ { 30, conj }, { 34, noivo } }) do
      local ok, v = pcall(game.troop_get_slot, 0, h, s[1])
      if h == s[2] then
        if ok and v ~= t then pcall(game.troop_set_slot, h, s[1], t) end
      elseif ok and v == t then
        pcall(game.troop_set_slot, h, s[1], -1)
      end
    end
  end
  pcall(game.troop_set_slot, t, 7, co_num(w.fama) or co_num(perfil.kit_fama) or 0)
  local rh = {}
  for sh, sv in (w.relacoes or ""):gmatch("(%d+):(%-?%d+)") do rh[tonumber(sh)] = tonumber(sv) end
  for h = F.heroiIni, F.heroiFim do
    local ok, v = pcall(game.troop_get_slot, 0, h, 22)
    local quer = rh[h] or 0
    if ok and v ~= quer then pcall(game.troop_set_slot, h, 22, quer) end
  end
  local scN = CO.script("script_update_all_notes")
  if scN then pcall(game.call_script, scN) end
  return #comps
end

function CO.pc2_salvar()
  if CO.e2 ~= "aplicado" or not CO.e2Arq then return end   -- nunca grava antes de restaurar (gravaria o estado do PC1)
  local ok, txt = pcall(CO.mundo_coletar)
  if ok then
    escrever(CO.e2Arq, txt)
  elseif not CO.e2Erro then
    CO.e2Erro = true
    log("estado do PC2: nao consegui gravar: " .. tostring(txt))
  end
end

function CO.pc2_tick(agora)
  if CO.e2 == "sem_perfil" and perfilEstado == "esperando" then CO.e2 = "esperando" end   -- v93: achou personagem depois
  if CO.e2 == "esperando" then
    if perfilEstado == "esperando" then return end      -- primeiro o perfil (nome, atributos...), ~3 s apos entrar
    if perfilEstado ~= "aplicado" or not perfilBase then
      CO.e2 = "sem_perfil"                                -- sem personagem proprio: fica com o do host
      return
    end
    local pb = perfilBase
    local pid = tostring(pb.id)
    local antigo = ler_pares(CO.E2_ARQ)                  -- arquivo da v43/v44 (tudo junto): migra uma vez
    if antigo.perfil ~= pid then antigo = {} end
    -- 1) personagem
    local modo, okP, errP = nil, true, nil
    if pb.inv or pb.ouro then
      modo = "salvo no perfil"
      okP, errP = pcall(function() CO.inv_aplicar(pb.inv or ""); CO.pc2_ouro(co_num(pb.ouro) or 0) end)
    elseif pb.kit_itens or pb.kit_ouro then
      local n, faltam
      okP, n, faltam = pcall(CO.kit_aplicar, pb)
      modo = okP and ("kit inicial da origem (" .. tostring(n) .. " itens" ..
             ((faltam and #faltam > 0) and ("; sem id: " .. table.concat(faltam, ",")) or "") .. ")") or "kit inicial"
      if not okP then errP = n end
    elseif antigo.inv then
      modo = "do arquivo antigo coop_pc2_estado.txt"
      okP, errP = pcall(function() CO.inv_aplicar(antigo.inv); CO.pc2_ouro(co_num(antigo.ouro) or 0) end)
    else
      modo = "vazio (perfil sem kit: crie o personagem de novo no criador para ganhar o kit da origem)"
      okP, errP = pcall(function() CO.inv_aplicar(""); CO.pc2_ouro(CO.OURO_INICIAL) end)
    end
    CO.bandeira_aplicar(pb.bandeira or antigo.bandeira)
    log("estado do PC2: personagem (ouro/itens) " .. modo .. (okP and "" or (" FALHOU: " .. tostring(errP))))
    -- 2) mundo
    local mid = CO.mundo_id("join")
    CO.e2Arq = "coop_pc2_mundo_" .. tostring(mid) .. ".txt"
    local w = ler_pares(CO.e2Arq)
    local origem = "salvo"
    -- v46: na 1a sessao de um mundo o save chega ao PC2 antes do host gravar o id -> o PC2 guarda em "_0".
    -- Quando o id real aparece, o "_0" (deste personagem) e o estado de verdade: migra para o arquivo do id.
    local w0 = (mid ~= 0) and ler_pares("coop_pc2_mundo_0.txt") or {}
    if w0.versao and w0.perfil == pid then
      w, origem = w0, "migrado do coop_pc2_mundo_0.txt (1a sessao, antes do id do mundo)"
    elseif not (w.versao and w.perfil == pid) then
      if antigo.versao then w, origem = antigo, "migrado do arquivo antigo" else w, origem = {}, "primeira vez neste mundo" end
    end
    local okW, comps = pcall(CO.mundo_aplicar, w, pb)
    -- v136: personagem criado dentro do jogo: comeca ao lado da cidade escolhida
    local cid = origem == "primeira vez neste mundo" and co_num(pb.kit_cidade)
    if okW and cid and CO.eh_centro(cid) then
      local okC, errC = pcall(game.party_relocate_near_party, game.const.p_main_party, cid, 1)
      pcall(game.set_camera_follow_party, game.const.p_main_party)
      log("perfil: personagem novo colocado perto da cidade " .. cid .. (okC and "" or (" FALHOU: " .. tostring(errC))))
    end
    local okMq, nMq = pcall(CO.missoes_restaurar, w)                -- v47: missoes do PC2 de volta ao diario
    log("estado do PC2: missoes " .. (okMq and (tostring(nMq) .. " restaurada(s) no diario, " .. CO.mis_npend() .. " esperando o grupo dela") or ("FALHOU: " .. tostring(nMq))))
    local nT = 0
    for _ in ((w.tropas or "") .. ";"):gmatch("(%d+:%d+[^;]*);") do nT = nT + 1 end
    log(string.format("estado do PC2: mundo %s (%s): %s", tostring(mid), origem,
        okW and ("posicao " .. tostring(w.pos or "(a do save)") .. ", " .. nT .. " tipo(s) de tropa, " .. tostring(comps) ..
                 " companheiro(s), politica, relacoes e casamento aplicados") or ("FALHOU: " .. tostring(comps))))
    if okW and origem == "migrado do arquivo antigo" then escrever(CO.E2_ARQ, "") end
    if okW and w == w0 then escrever("coop_pc2_mundo_0.txt", "") end
    CO.e2 = (okP and okW) and "aplicado" or "erro"
    CO.e2T = agora + 10000
    if CO.e2 == "aplicado" then CO.pc2_salvar() end
  elseif CO.e2 == "aplicado" then
    local okP, errP = pcall(CO.missoes_pendentes, agora)            -- v132
    if not okP then aviso_unico("mpend", "missoes: erro ao trazer de volta: " .. tostring(errP)) end
    if agora >= CO.e2T then
      CO.e2T = agora + 10000
      CO.pc2_salvar()
    end
  end
end


-- ---------------------------------------------------------------------------------
-- v47: REINO, FEUDOS E MISSOES DE CADA JOGADOR
-- Em CADA PC:  eu = trp_player, meu reino = fac_player_supporters_faction (vermelho)
--              o outro = trp_coop_outro_jogador, reino dele = fac_coop_outro_reino (preto)
-- O save do host esta nos termos do PC1. O PC2, ao carregar, TROCA os dois lados (feudos, faccoes de grupos e
-- lordes, relacoes, slots, nomes, casamentos) e nunca grava o mundo. Tudo que um PC manda e escrito nos termos
-- dele; quem recebe sempre troca (CO.tf/CO.tt), nos dois sentidos.
-- Cada jogador e a autoridade do PROPRIO reino: a cada 1 s monta um resumo (|rk|) com nome, bandeira, reino em
-- que esta, homenagem, estado/nome/relacoes do proprio reino, feudos dele e do reino, vassalos e casamento. O outro
-- aplica quando o resumo muda. A replica do mundo nao mexe em feudo de jogador (so registra perdas para a IA).
-- Missoes: as do PC1 ficam no save; o PC2 cancela (so no PC dele) as do PC1 ao entrar e restaura as dele, que ficam
-- no arquivo de mundo dele (slots + textos do diario, guardados quando a missao comeca).
-- ---------------------------------------------------------------------------------
CO.COR_MEU, CO.COR_OUTRO = 0xFF4433, 0x1A1A1A
CO.ganhoT, CO.rkCentros, CO.rkLordes, CO.rkX, CO.rkLX = {}, {}, {}, {}, {}
CO.rkTexto, CO.rkT, CO.rkUlt, CO.trocado, CO.reinosOk = nil, -100000, nil, false, false
CO.mtxt = {}

-- mundo novo / voltou ao menu: tudo de reino recomeca (o PC2 troca de novo o proximo mundo)
function CO.reinos_reiniciar()
  CO.ganhoT, CO.rkCentros, CO.rkLordes, CO.rkX, CO.rkLX = {}, {}, {}, {}, {}
  CO.rkTexto, CO.rkT, CO.rkUlt, CO.trocado, CO.reinosOk, CO.trocaTentada = nil, -100000, nil, false, false, false
  CO.mtxt, CO.mPend, CO.mAlvo = {}, {}, {}                -- v132
  CO.vas, CO.vasTomei = {}, {}                          -- v122
  CO.mundoRuim, CO.mundoRuimT = false, nil
  CO.prov, CO.relUlt, CO.relReino, CO.outroInim = nil, nil, nil, nil     -- v129
end

function CO.tf(f)
  local s, o = game.const.fac_player_supporters_faction, game.const.fac_coop_outro_reino
  if not (o and s) then return f end
  if CO.sou_extra() and (f == s or f == o) then return o end      -- 3-4 jogadores: nada dos outros vira meu
  if f == s then return o elseif f == o then return s end
  return f
end

function CO.tt(t)
  local p, o = game.const.trp_player, game.const.trp_coop_outro_jogador
  if not (o and p) then return t end
  if CO.sou_extra() and (t == p or t == o) then return o end
  if t == p then return o elseif t == o then return p end
  return t
end

function CO.limpo(s) return (tostring(s or ""):gsub("[|;=\r\n]", " ")) end

function CO.maxid(arquivo, prefixo)
  CO.id(arquivo, "__carregar__")
  local m = -1
  for n, v in pairs(CO.ids[arquivo] or {}) do
    if n:sub(1, #prefixo) == prefixo and v > m then m = v end
  end
  return m + 1
end

function CO.faixas2()
  local c, F = game.const, CO.faixas()
  F.centroIni, F.centroFim = c.p_town_1 or 1, (c.p_salt_mine or 1) - 1
  F.lordeIni, F.lordeFim = c.trp_knight_1_1 or 0, F.damaIni - 1
  return F
end

function CO.reinos_ok()
  local c = game.const
  if c.fac_coop_outro_reino and c.trp_coop_outro_jogador then return true end
  aviso_unico("reinos", "reinos: faltam fac_coop_outro_reino/trp_coop_outro_jogador em lua\\msfiles (recompile e copie ID_factions.py e ID_troops.py)")
  return false
end

-- dono de cidade/castelo/vila (com o script do modulo; garante a faccao no fim)
-- v133: o lugar trocou de reino NESTE PC por aviso do outro: anota de quem era (o jogo base usa isso para o reino que
-- perdeu querer de volta; script_give_center_to_lord nao anota) e tira de la os lordes que nao sao do novo dono
function CO.centro_mudou(id, antes)
  local ok, f = pcall(game.store_faction_of_party, 0, id)
  antes = co_num(antes)
  if not (ok and antes and co_num(f) and f ~= antes) then return end
  pcall(game.party_set_slot, id, 62, antes)                       -- slot_center_ex_faction
  local sc = CO.script("script_coop_centro_mudou")
  if sc then pcall(game.call_script, sc, id) end
end

function CO.dar_centro(id, lorde, fac)
  local okA, facAntes = pcall(game.store_faction_of_party, 0, id)
  local okL, ll = pcall(game.party_get_slot, 0, id, 7)
  if okL and ll ~= lorde then
    local sL = CO.script("script_give_center_to_lord")
    if lorde < 0 or not (sL and pcall(game.call_script, sL, id, lorde, 0)) then pcall(game.party_set_slot, id, 7, lorde) end
  end
  local okF, lf = pcall(game.store_faction_of_party, 0, id)
  if okF and lf ~= fac then
    local sF = CO.script("script_give_center_to_faction_while_maintaining_lord")
    if not (sF and pcall(game.call_script, sF, id, fac)) then pcall(game.party_set_faction, id, fac) end
    local okF2, lf2 = pcall(game.store_faction_of_party, 0, id)
    if okF2 and lf2 ~= fac then pcall(game.party_set_faction, id, fac) end
  end
  if lorde == game.const.trp_coop_outro_jogador then
    local _, ban = pcall(game.troop_get_slot, 0, lorde, CO.BAN_SLOT)
    pcall(game.party_set_banner_icon, id, CO.bandeira_icone(ban))
  end
  if okA then CO.centro_mudou(id, facAntes) end
end

function CO.troop_faccao(t, fac)
  local ok, f = pcall(game.store_troop_faction, 0, t)
  if ok and f ~= fac then pcall(game.troop_set_faction, t, fac) end
  local okP, p = pcall(game.troop_get_slot, 0, t, 10)              -- slot_troop_leaded_party
  if okP and co_num(p) and p > 0 then
    local okA, viva = pcall(game.party_is_active, p)
    if okA and viva == true then
      local okPF, pf = pcall(game.store_faction_of_party, 0, p)
      if okPF and pf ~= fac then pcall(game.party_set_faction, p, fac) end
    end
  end
end

-- os dois PCs, a cada mundo carregado: cores e o reino/lorde do outro jogador prontos
function CO.iniciar_reinos(papel)
  if not CO.reinos_ok() then return end
  local c = game.const
  local S, O, Q = c.fac_player_supporters_faction, c.fac_coop_outro_reino, c.trp_coop_outro_jogador
  if papel == "host" then
    local _, marca = pcall(game.faction_get_slot, 0, O, 199)
    if marca ~= 1 then                                          -- 1a vez neste save: reino do PC2 inativo
      pcall(game.faction_set_slot, O, 21, 2)                    -- slot_faction_state = sfs_inactive
      pcall(game.faction_set_slot, O, 11, Q)                    -- slot_faction_leader
      pcall(game.faction_set_slot, O, 199, 1)
      pcall(game.troop_set_slot, Q, 10, -1)
      local nf = CO.maxid("ID_factions.py", "fac_")
      local reinoIni, reinoFim = S, (c.fac_kingdoms_end or 21) - 1
      for f = 0, nf - 1 do                                      -- fora dos reinos: igual ao reino do jogador
        if f ~= S and f ~= O and not (f >= reinoIni and f <= reinoFim) then
          local ok, r = pcall(game.store_relation, 0, S, f)
          if ok and co_num(r) then pcall(game.set_relation, O, f, r) end
        end
      end
      log("reinos: reino e lorde do outro jogador criados neste save (inativos ate ele ter um reino)")
    end
  end
  pcall(game.faction_set_color, S, CO.COR_MEU)
  pcall(game.faction_set_color, O, CO.corVerm and CO.COR_MEU or CO.COR_OUTRO)
  CO.reinosOk = true
end

-- PC2: troca os lados do save do host (uma vez por mundo, antes de tudo)
function CO.trocar_mundo()
  if not CO.reinos_ok() then return false end
  local c, F = game.const, CO.faixas2()
  local S, O, P, Q = c.fac_player_supporters_faction, c.fac_coop_outro_reino, c.trp_player, c.trp_coop_outro_jogador
  -- v72: um mundo que JA foi trocado (o PC2 salvou por cima do sg08.sav) nunca e trocado de novo: trocar duas vezes
  -- inverte tudo (o PC2 vira o PC1, feudos e reino mudam de dono) e a replica levava isso ao PC1
  local okJa, ja = pcall(game.party_get_slot, 0, c.p_main_party, CO.TROCADO_SLOT)
  if okJa and co_num(ja) == 1 then
    CO.mundoRuim = true
    log("reinos: ESTE MUNDO FOI SALVO NO PC2 (ja esta trocado): nao vou usar. Saia e entre de novo para receber o mundo do host")
    return false
  end
  game.str_store_troop_name(5, P)
  local nomeHost = game.s5
  local pol = CO.politica_ler()
  -- 1) slots das duas faccoes (lider e marechal sao tropas: trocados tambem)
  for s = 0, 199 do
    local _, a = pcall(game.faction_get_slot, 0, S, s)
    local _, b = pcall(game.faction_get_slot, 0, O, s)
    a, b = co_num(a) or 0, co_num(b) or 0
    if s == 8 or s == 11 then a, b = CO.tt(a), CO.tt(b) end
    pcall(game.faction_set_slot, S, s, b)
    pcall(game.faction_set_slot, O, s, a)
  end
  -- v129: tregua, ressentimento e danos de guerra que cada reino guarda sobre o reino do HOST nao valem para o meu
  for f = S + 1, (c.fac_kingdoms_end or 21) - 1 do
    for _, b in ipairs({ 120, 130, 140 }) do pcall(game.faction_set_slot, f, b, 0) end
  end
  -- 2) nomes
  game.str_store_faction_name(5, S)
  local nS = game.s5
  game.str_store_faction_name(5, O)
  local nO = game.s5
  pcall(game.faction_set_name, S, nO)
  pcall(game.faction_set_name, O, nS)
  -- 3) relacoes com todas as outras faccoes
  local nf = CO.maxid("ID_factions.py", "fac_")
  local fp = c.fac_player_faction
  for f = 0, nf - 1 do
    -- v72: a relacao de "eu" (fac_player_faction) com o meu reino e pessoal: nao troca. Antes o PC2 ficava com a
    -- relacao do PC1 com o reino do outro (0, neutra) no lugar da relacao com o proprio reino (100 no jogo base)
    if f ~= S and f ~= O and f ~= fp then
      local okS, rs = pcall(game.store_relation, 0, S, f)
      local okO, ro = pcall(game.store_relation, 0, O, f)
      if okS and okO then pcall(game.set_relation, S, f, ro); pcall(game.set_relation, O, f, rs) end
    end
  end
  -- 4) grupos: faccao; cidades/castelos/vilas: lorde
  local nG, nC = 0, 0
  for id = 0, 3000 do
    local okA, viva = pcall(game.party_is_active, id)
    if okA and viva == true then
      local okF, f = pcall(game.store_faction_of_party, 0, id)
      if okF and (f == S or f == O) then pcall(game.party_set_faction, id, CO.tf(f)); nG = nG + 1 end
      if id >= F.centroIni and id <= F.centroFim then
        local okL, l = pcall(game.party_get_slot, 0, id, 7)
        if okL and (l == P or l == Q) then pcall(game.party_set_slot, id, 7, CO.tt(l)); nC = nC + 1 end
      end
    end
  end
  -- 5) lordes, damas, companheiros: faccao; casamento/noivado apontando para um jogador
  local nT = 0
  for t = F.heroiIni, F.heroiFim do
    local ok, f = pcall(game.store_troop_faction, 0, t)
    if ok and (f == S or f == O) then pcall(game.troop_set_faction, t, CO.tf(f)); nT = nT + 1 end
    for _, s in ipairs({ 30, 34 }) do
      local okS, v = pcall(game.troop_get_slot, 0, t, s)
      if okS and (v == P or v == Q) then pcall(game.troop_set_slot, t, s, CO.tt(v)) end
    end
  end
  -- 5b) v58: a minha posicao politica segundo o MUNDO (o host guarda: lorde do outro jogador = eu, slot 952 = ja tem)
  CO.pc2Pol = nil
  local okM, marcado = pcall(game.troop_get_slot, 0, Q, 952)
  if CO.sou_extra() then                  -- 3-4 jogadores: o que o save guarda em Q e do jogador 2: comeco sem reino
    marcado = 0
    pcall(game.faction_set_slot, S, 21, 2)                       -- sfs_inactive
    pcall(game.faction_set_slot, S, 11, -1)
    for f = S + 1, (c.fac_kingdoms_end or 21) - 1 do pcall(game.set_relation, S, f, 0) end
    pcall(game.set_relation, S, O, 0)
  end
  local okQ, fq = pcall(game.store_troop_faction, 0, Q)
  if okM and marcado == 1 and okQ and co_num(fq) then
    local f = CO.tf(fq)                                  -- nos meus termos
    local ehReino = f == S or f == O or (f > S and f <= (c.fac_kingdoms_end or 21) - 1)   -- v122: O = vassalo do host
    local _, hom = pcall(game.troop_get_slot, 0, Q, 950)
    CO.pc2Pol = { reino = ehReino and f or 0, hom = co_num(hom) or 0 }
  end
  -- v59: o meu reino esta ativo e eu sou o lider dele no mundo -> sou rei/rainha (vale mais que qualquer arquivo)
  local _, stS = pcall(game.faction_get_slot, 0, S, 21)
  local _, liderS = pcall(game.faction_get_slot, 0, S, 11)
  if co_num(stS) == 0 and co_num(liderS) == P then CO.pc2Pol = { reino = S, hom = 0, rei = true } end
  if CO.pc2Pol then
    log("reinos: no mundo eu estou no reino " .. CO.pc2Pol.reino .. (CO.pc2Pol.rei and " (sou o governante)" or (" (homenagem " .. CO.pc2Pol.hom .. ")")))
  end
  -- 6) o outro jogador (PC1 aqui): nome, bandeira, sem party, faccao = reino dele
  pcall(game.troop_set_name, Q, nomeHost)
  local _, banHost = pcall(game.troop_get_slot, 0, P, CO.BAN_SLOT)
  pcall(game.troop_set_slot, Q, CO.BAN_SLOT, co_num(banHost) or 0)
  pcall(game.troop_set_slot, Q, 10, -1)
  if pol and co_num(pol[1]) and pol[1] > 0 then pcall(game.troop_set_faction, Q, CO.tf(pol[1])) end
  -- 6b) v122: campanha: a decidida pelo host estava nas variaveis do save e a minha nos slots 954/955 do meu lorde
  do
    local le, gr = CO.script("script_coop_marechal_ler"), CO.script("script_coop_marechal_gravar")
    local _, e1 = pcall(game.troop_get_slot, 0, Q, 954)
    local _, a1 = pcall(game.troop_get_slot, 0, Q, 955)
    if le and gr and pcall(game.call_script, le) then
      local e0, a0 = co_num(game.reg0) or 0, co_num(game.reg1) or -1
      e1, a1 = co_num(e1) or 0, co_num(a1) or -1
      if e1 == 0 then a1 = -1 elseif a1 > (rep_max_fixa() or 0) then a1 = c.p_main_party end   -- era o meu fantasma la
      pcall(game.call_script, gr, e1, a1)
      pcall(game.troop_set_slot, Q, 954, e0)
      pcall(game.troop_set_slot, Q, 955, (e0 ~= 0 and a0 ~= c.p_main_party) and a0 or -1)      -- o resumo dele acerta
    end
    pcall(game.troop_set_slot, Q, 953, 0)
  end
  -- 7) missoes do PC1: canceladas so aqui (o PC2 restaura as dele depois do perfil)
  local nq, nM = CO.maxid("ID_quests.py", "qst_"), 0
  local sc = CO.script("script_cancel_quest")
  for q = 0, nq - 1 do
    local ok, ativa = pcall(game.check_quest_active, q)
    if ok and ativa == true then
      if not (sc and pcall(game.call_script, sc, q)) then pcall(game.cancel_quest, q) end
      nM = nM + 1
    end
  end
  CO.trocado = true
  pcall(game.party_set_slot, c.p_main_party, CO.TROCADO_SLOT, 1)   -- v72: marca (so existe no mundo do PC2)
  log(string.format("reinos: mundo do host trocado para o PC2 (%d grupos, %d feudos, %d lordes/damas; o PC1 aqui e '%s'; %d missao(oes) do PC1 tiradas do meu diario)",
      nG, nC, nT, tostring(nomeHost), nM))
  return true
end

-- resumo do MEU lado (nos meus termos)
function CO.rk_montar(agora)
  local c, F = game.const, CO.faixas2()
  local S, O, P = c.fac_player_supporters_faction, c.fac_coop_outro_reino, c.trp_player
  local L = {}
  game.str_store_troop_name(5, P)
  L[#L + 1] = "n=" .. CO.limpo(game.s5)
  local _, ban = pcall(game.troop_get_slot, 0, P, CO.BAN_SLOT)
  L[#L + 1] = "b=" .. (co_num(ban) or 0)
  local pol = CO.politica_ler()
  if pol then L[#L + 1] = "k=" .. (co_num(pol[1]) or 0); L[#L + 1] = "h=" .. (co_num(pol[2]) or 0) end
  local _, st = pcall(game.faction_get_slot, 0, S, 21)
  L[#L + 1] = "st=" .. (co_num(st) or 2)
  game.str_store_faction_name(5, S)
  L[#L + 1] = "fn=" .. CO.limpo(game.s5)
  local R = {}
  for f = (S + 1), (c.fac_kingdoms_end or 21) - 1 do
    local ok, v = pcall(game.store_relation, 0, S, f)
    if ok and co_num(v) then R[#R + 1] = f .. ":" .. co_num(v) end
  end
  local okO, vO = pcall(game.store_relation, 0, S, O)
  if okO and co_num(vO) then R[#R + 1] = O .. ":" .. co_num(vO) end
  L[#L + 1] = "r=" .. table.concat(R, ",")
  -- feudos meus ou do meu reino
  local C, atual = {}, {}
  for id = F.centroIni, F.centroFim do
    local okL, l = pcall(game.party_get_slot, 0, id, 7)
    local okF, f = pcall(game.store_faction_of_party, 0, id)
    if okL and okF and (l == P or f == S) then
      atual[id] = true
      C[#C + 1] = id .. ":" .. l .. ":" .. f
      if not CO.rkCentros[id] then CO.ganhoT[id] = agora end
    end
  end
  for id in pairs(CO.rkCentros) do
    if not atual[id] then CO.rkX[id] = agora + 60000 end      -- saiu: vai no resumo por 60 s
  end
  CO.rkCentros = atual
  L[#L + 1] = "c=" .. table.concat(C, ",")
  -- v48: guarnicao dos feudos que sao MEUS (eu decido quem fica la; o outro PC copia)
  local G = {}
  for id in pairs(atual) do
    local _, l = pcall(game.party_get_slot, 0, id, 7)
    if l == P then G[#G + 1] = id .. "/" .. CO.pilhas(id) end
  end
  table.sort(G)
  L[#L + 1] = "g=" .. table.concat(G, "!")
  local X = {}
  for id, ate in pairs(CO.rkX) do
    if ate < agora or atual[id] then CO.rkX[id] = nil
    else
      local _, l = pcall(game.party_get_slot, 0, id, 7)
      local _, f = pcall(game.store_faction_of_party, 0, id)
      X[#X + 1] = id .. ":" .. (co_num(l) or -1) .. ":" .. (co_num(f) or 0)
    end
  end
  L[#L + 1] = "x=" .. table.concat(X, ",")
  -- vassalos do meu reino
  local V, vAtual = {}, {}
  for t = F.lordeIni, F.lordeFim do
    local ok, f = pcall(game.store_troop_faction, 0, t)
    if ok and f == S then vAtual[t] = true; V[#V + 1] = tostring(t) end
  end
  do                                                          -- v123: companheiros que viraram vassalos tambem
    local ci, cf = CO.comp_faixa()
    for t = ci, cf do
      local ok, f = pcall(game.store_troop_faction, 0, t)
      if CO.slot_t(t, 2) == 2 and ok and f == S and not CO.compOutro[t] then vAtual[t] = true; V[#V + 1] = tostring(t) end
    end
    L[#L + 1] = "cv=" .. CO.comp_texto()
  end
  for t in pairs(CO.rkLordes) do if not vAtual[t] then CO.rkLX[t] = agora + 60000 end end
  CO.rkLordes = vAtual
  L[#L + 1] = "l=" .. table.concat(V, ",")
  local LX = {}
  for t, ate in pairs(CO.rkLX) do
    if ate < agora or vAtual[t] then CO.rkLX[t] = nil
    else
      local _, f = pcall(game.store_troop_faction, 0, t)
      LX[#LX + 1] = t .. ":" .. (co_num(f) or 0)
    end
  end
  L[#L + 1] = "lx=" .. table.concat(LX, ",")
  local _, sp = pcall(game.troop_get_slot, 0, P, 30)
  local _, nv = pcall(game.troop_get_slot, 0, P, 34)
  L[#L + 1] = "sp=" .. (co_num(sp) or -1)
  L[#L + 1] = "nv=" .. (co_num(nv) or -1)
  -- v57: para o diario do outro PC (personagem): fama, sexo e rosto
  local _, fama = pcall(game.troop_get_slot, 0, P, 7)
  L[#L + 1] = "fa=" .. (co_num(fama) or 0)
  local okT, tipo = pcall(game.troop_get_type, 0, P)
  if okT and co_num(tipo) then L[#L + 1] = "tp=" .. co_num(tipo) end
  for alt = 0, 1 do
    local okF, f = pcall(face_ler, alt)
    if okF and f and not f:find("[;=|]") then L[#L + 1] = "f" .. alt .. "=" .. f end
  end
  local okVa, errVa = pcall(CO.vas_montar, L, agora)          -- v122: rei, marechal, campanha, ordens, conquistas
  if not okVa then aviso_unico("vasm", "vassalagem: erro no resumo: " .. tostring(errVa)) end
  return table.concat(L, ";")
end

-- texto que vai junto com a minha posicao (recalculado a cada 1 s)
function CO.rk_texto(agora, papel)
  if not (CO.reinosOk and (papel == "host" or (CO.trocado and CO.e2 == "aplicado"))) then return "" end
  if agora - CO.rkT >= 1000 then
    CO.rkT = agora
    local ok, txt = pcall(CO.rk_montar, agora)
    if ok then CO.rkTexto = txt else aviso_unico("rkm", "reinos: erro ao montar o resumo: " .. tostring(txt)) end
  end
  return CO.rkTexto and ("|rk|" .. CO.rkTexto) or ""
end

-- v122: somos rei e vassalo? k = reino dele, nos termos dele (o reino dele e S la; o meu e O la)
function CO.vas_juntos(k)
  local O, pol = game.const.fac_coop_outro_reino, CO.politica_ler()
  return k == O or (pol ~= nil and co_num(pol[1]) == O)
end

function CO.vas_sou_dele()
  local pol = CO.politica_ler()
  return pol ~= nil and co_num(pol[1]) == game.const.fac_coop_outro_reino
end

-- aplica o resumo do OUTRO jogador (nos termos dele -> troca)
function CO.rk_aplicar(txt)
  local c, F = game.const, CO.faixas2()
  local S, O, P, Q = c.fac_player_supporters_faction, c.fac_coop_outro_reino, c.trp_player, c.trp_coop_outro_jogador
  local d = {}
  for k, v in (txt .. ";"):gmatch("(%w+)=([^;]*);") do d[k] = v end
  if d.n and d.n ~= "" then pcall(game.troop_set_name, Q, d.n) end
  if co_num(d.b) then
    local _, bAntes = pcall(game.troop_get_slot, 0, Q, CO.BAN_SLOT)
    pcall(game.troop_set_slot, Q, CO.BAN_SLOT, co_num(d.b))
    if bAntes ~= co_num(d.b) and co_num(d.b) > 0 then pcall(CO.bandeira_outro, co_num(d.b)) end     -- v123: trocou de bandeira
  end
  local okCv, errCv = pcall(CO.comp_receber, d.cv)            -- v123: companheiros vassalos dele
  if not okCv then aviso_unico("compv", "companheiros vassalos: erro: " .. tostring(errCv)) end
  -- v57: diario: o outro jogador aparece em Personagens (fama, sexo, rosto) e o reino dele em Faccoes
  pcall(game.troop_set_note_available, Q, 1)
  pcall(game.troop_set_slot, Q, 2, 2)                        -- slot_troop_occupation = slto_kingdom_hero
  if co_num(d.fa) then pcall(game.troop_set_slot, Q, 7, co_num(d.fa)) end
  if co_num(d.tp) then
    local okT, t0 = pcall(game.troop_get_type, 0, Q)
    if not (okT and t0 == co_num(d.tp)) then pcall(game.troop_set_type, Q, co_num(d.tp)) end
  end
  for alt = 0, 1 do
    local f = d["f" .. alt]
    if f and f ~= "" then pcall(game.troop_set_face_keys, Q, f, alt) end
  end
  pcall(game.faction_set_note_available, O, (co_num(d.st) == 0) and 1 or 0)
  local k = co_num(d.k)
  if k and k > 0 then pcall(game.troop_set_faction, Q, CO.tf(k))
  elseif k == 0 then pcall(game.troop_set_faction, Q, c.fac_commoners or c.fac_neutral) end   -- v58: sem reino
  -- v58: o mundo guarda a posicao do outro jogador (reino = faccao do lorde dele; homenagem num slot), para ele
  -- ser reconhecido como rei/vassalo ao entrar mesmo com um arquivo antigo
  if co_num(d.h) then pcall(game.troop_set_slot, Q, 950, co_num(d.h)) end
  if k then pcall(game.troop_set_slot, Q, 952, 1) end
  -- o reino dele
  if co_num(d.st) then pcall(game.faction_set_slot, O, 21, co_num(d.st)) end
  pcall(game.faction_set_slot, O, 11, Q)
  if d.fn and d.fn ~= "" then pcall(game.faction_set_name, O, d.fn) end
  pcall(game.faction_set_color, O, CO.corVerm and CO.COR_MEU or CO.COR_OUTRO)
  for sf, sv in (d.r or ""):gmatch("(%d+):(%-?%d+)") do
    local f = CO.tf(tonumber(sf))
    local ok, v = pcall(game.store_relation, 0, O, f)
    if f == O then ok = false end                                    -- (jogador 3/4)
    local sv2 = tonumber(sv)
    if f == S and sv2 < 12 and CO.vas_juntos(k) then sv2 = 12 end   -- v122: rei e vassalo: a relacao antiga nao volta
    if f == S and sv2 > -40 and CO.vas.trai then sv2 = -40 end      -- v125: traicao que ele ainda nao soube
    if f == S and (CO.vas.gp or d.gp) then sv2 = v end                -- v129: guerra/paz entre os dois reis: vale a decisao numerada
    if ok and v ~= sv2 then
      pcall(game.set_relation, O, f, sv2)
      if CO.reino_npc(f) and (v < 0) ~= (sv2 < 0) then            -- v133: guerra/paz dele com um reino da IA
        local scG = CO.script("script_coop_guerra_mudou")
        if scG then pcall(game.call_script, scG, f, sv2 < 0 and 1 or 0) end
      end
    end
  end
  -- feudos dele / do reino dele
  local nC = 0
  for sid, sl, sf in (d.c or ""):gmatch("(%d+):(%-?%d+):(%-?%d+)") do
    local id, l, f = tonumber(sid), CO.tt(tonumber(sl)), CO.tf(tonumber(sf))
    if id >= F.centroIni and id <= F.centroFim then
      local _, ll = pcall(game.party_get_slot, 0, id, 7)
      local _, lf = pcall(game.store_faction_of_party, 0, id)
      if ll ~= l or lf ~= f then
        if CO.vas.trai and CO.vas.trai[id] then
          -- v125: levei este feudo ao trair; ele ainda nao soube
        elseif ll == P and d.tr ~= "1" and (CO.ganhoT[id] or -1e9) > getTime() - 30000 then
          -- eu acabei de tomar este feudo: o meu resumo resolve
        elseif l == P and f == O and not CO.vas_sou_dele() then
          -- v122: resumo atrasado: ja sai (ou fui expulso) do reino dele e devolvi este feudo
        else
          CO.dar_centro(id, l, f); nC = nC + 1
          game.str_store_party_name(5, id)
          log(string.format("reinos: %s agora e do outro jogador/reino dele (lorde %d, faccao %d)", tostring(game.s5), l, f))
        end
      end
    end
  end
  for sid, sl, sf in (d.x or ""):gmatch("(%d+):(%-?%d+):(%-?%d+)") do  -- feudos que ele perdeu/entregou
    local id, l, f = tonumber(sid), CO.tt(tonumber(sl)), CO.tf(tonumber(sf))
    local _, ll = pcall(game.party_get_slot, 0, id, 7)
    local _, lf = pcall(game.store_faction_of_party, 0, id)
    if (ll == Q or lf == O) and (ll ~= l or lf ~= f) then CO.dar_centro(id, l, f); nC = nC + 1 end
  end
  -- v48: guarnicao dos feudos dele (fica igual a dele)
  for blk in ((d.g or "") .. "!"):gmatch("([^!]*)!") do
    local sid, lst = blk:match("^(%d+)/(.*)$")
    local id = tonumber(sid or "")
    if id then
      local _, ll = pcall(game.party_get_slot, 0, id, 7)
      if ll == Q then
        local antes = CO.pilhas(id)
        local okG, errG = pcall(CO.pilhas_aplicar, id, lst)   -- so tira/poe a diferenca
        if CO.pilhas(id) ~= antes or not okG then
          game.str_store_party_name(5, id)
          log(string.format("reinos: guarnicao de %s igual a do outro jogador (%s)%s", tostring(game.s5), lst,
              okG and "" or (" FALHOU: " .. tostring(errG))))
        end
      end
    end
  end
  -- vassalos dele
  for st in (d.l or ""):gmatch("(%d+)") do
    if not CO.esp_na_minha(tonumber(st)) then CO.troop_faccao(tonumber(st), O) end     -- v123: o meu companheiro continua meu
  end
  for st, sf in (d.lx or ""):gmatch("(%d+):(%-?%d+)") do
    local t = tonumber(st)
    local ok, f = pcall(game.store_troop_faction, 0, t)
    if ok and f == O then CO.troop_faccao(t, CO.tf(tonumber(sf))) end
  end
  -- casamento/noivado dele
  for _, par in ipairs({ { d.sp, 30 }, { d.nv, 34 } }) do
    local quem = co_num(par[1]) or -1
    for h = F.heroiIni, F.heroiFim do
      local ok, v = pcall(game.troop_get_slot, 0, h, par[2])
      if h == quem then
        if ok and v ~= Q and v ~= P then pcall(game.troop_set_slot, h, par[2], Q) end
      elseif ok and v == Q then
        pcall(game.troop_set_slot, h, par[2], -1)
      end
    end
  end
  local okVa, errVa = pcall(CO.vas_aplicar, d)                -- v122
  if not okVa then log("vassalagem: erro ao aplicar o resumo: " .. tostring(errVa)) end
  return nC
end

-- ---------- v48: tropas de grupos (party do jogador, guarnicao de feudo) ----------
-- pilhas de tropas (sem prisioneiros) como "tropa.qtd,tropa.qtd"
-- saudaveis = true: so os que podem lutar (sem os feridos), como na batalha do jogo base (v71)
function CO.pilhas(id, saudaveis)
  local P = {}
  local _, ns = pcall(game.party_get_num_companion_stacks, 0, id)
  for s = 0, (co_num(ns) or 0) - 1 do
    local _, tr = pcall(game.party_stack_get_troop_id, 0, id, s)
    local _, sz = pcall(game.party_stack_get_size, 0, id, s)
    sz = co_num(sz) or 0
    if saudaveis then
      local _, fe = pcall(game.party_stack_get_num_wounded, 0, id, s)
      sz = sz - math.max(0, co_num(fe) or 0)
    end
    if co_num(tr) and sz > 0 then P[#P + 1] = co_num(tr) .. "." .. sz end
  end
  return table.concat(P, ",")
end

-- v71: Cirurgia da minha party (para o servidor decidir morto/ferido como no jogo base)
function CO.minha_cirurgia()
  local c = game.const
  local ok, v = pcall(game.party_get_skill_level, 0, c.p_main_party, c.skl_surgery or 10)
  return (ok and co_num(v)) or 0
end

-- troca as tropas de um grupo pela lista recebida (nos termos de quem mandou). Herois (lordes, damas, companheiros)
-- nao sao copiados: sao unicos e podem estar em outro grupo aqui. O outro jogador vira o trp_coop_outro_jogador.
function CO.pilhas_aplicar(id, lista, comLider)
  local F = CO.faixas()
  local P, Q = game.const.trp_player, game.const.trp_coop_outro_jogador or -99
  local function copiavel(tr) return not (tr >= F.heroiIni and tr <= F.heroiFim) and tr ~= P and tr ~= Q end
  local quer, ordem = {}, {}
  for str, ssz in (lista or ""):gmatch("(%d+)%.(%d+)") do
    local tr = CO.tt(tonumber(str))
    if copiavel(tr) then
      if not quer[tr] then ordem[#ordem + 1] = tr end
      quer[tr] = (quer[tr] or 0) + tonumber(ssz)
    end
  end
  -- o que ja esta la e nao deve estar sai; o que falta entra (sem mexer em herois que estejam la)
  local tem = {}
  local _, ns = pcall(game.party_get_num_companion_stacks, 0, id)
  for s = 0, (co_num(ns) or 0) - 1 do
    local _, tr = pcall(game.party_stack_get_troop_id, 0, id, s)
    local _, sz = pcall(game.party_stack_get_size, 0, id, s)
    tr = co_num(tr)
    if tr and copiavel(tr) then tem[tr] = (tem[tr] or 0) + (co_num(sz) or 0) end
  end
  for tr, n in pairs(tem) do
    local q = quer[tr] or 0
    if n > q then pcall(game.party_remove_members, id, tr, n - q) end
  end
  for _, tr in ipairs(ordem) do
    local n = tem[tr] or 0
    if quer[tr] > n then pcall(game.party_add_members, id, tr, quer[tr] - n) end
  end
end

-- meu nome e minhas tropas, junto com a minha posicao (recalculado a cada 1 s)
function CO.minha_party_texto(agora)
  if agora - (CO.mpT or -100000) >= 1000 then
    CO.mpT = agora
    local c = game.const
    game.str_store_troop_name(5, c.trp_player)
    local nm = (tostring(game.s5 or ""):gsub("[|\r\n]", " "))
    -- v72: o PC2, antes de aplicar o perfil, ainda tem o personagem do host: nao manda esse nome (o PC1 via
    -- a party do PC2 trocar para "rick" e voltar)
    -- v93: sem personagem para este mundo o PC2 fica parado e escondido: tambem nao manda o nome do host
    if ultimoStatus and ultimoStatus.role == "join" and perfilEstado ~= "aplicado" then nm = "" end
    CO.mpTexto = "|nm|" .. nm .. "|tp|" .. CO.pilhas(c.p_main_party)
    -- v58: espaco livre na minha party (para quem me doa tropas nao mandar alem do que cabe)
    local okC, capT = pcall(game.party_get_free_companions_capacity, 0, c.p_main_party)
    local okP, capP = pcall(game.party_get_free_prisoners_capacity, 0, c.p_main_party)
    CO.mpTexto = CO.mpTexto .. "|cap|" .. math.max(0, okC and co_num(capT) or 0) .. "|" .. math.max(0, okP and co_num(capP) or 0)
    CO.mpTexto = CO.mpTexto .. "|eq|" .. CO.meu_eq()          -- v65: meu equipamento (para a batalha entre jogadores)
    -- v71: tropas que podem lutar (sem feridos) e minha Cirurgia, tambem para a batalha entre jogadores
    CO.mpTexto = CO.mpTexto .. "|ts|" .. CO.pilhas(c.p_main_party, true) .. "|cir|" .. CO.minha_cirurgia()
  end
  return CO.mpTexto or ""
end

-- a party que representa o outro jogador fica com as tropas dele (e ele mesmo, como heroi, na frente)
function CO.fantasma_tropas(id, lista)
  CO.pilhas_aplicar(id, lista)
  local Q = game.const.trp_coop_outro_jogador
  if Q then
    local okC, n = pcall(game.party_count_members_of_type, 0, id, Q)
    if not (okC and (co_num(n) or 0) > 0) then pcall(game.party_add_leader, id, Q) end
  end
  local okL, total = pcall(game.party_get_num_companions, 0, id)
  if okL and (co_num(total) or 0) == 0 then pcall(game.party_add_members, id, game.const.trp_looter, 1) end  -- nunca vazia
  if not CO.ghTpLog then
    CO.ghTpLog = true
    log("party do outro jogador: agora mostra as tropas de verdade dele (" .. lista .. ")")
  end
end

-- ---------- missoes do PC2 ----------
-- chamada pelo script start_quest do modulo (os dois PCs): guarda os textos do diario
function coop_missao_iniciada(q, data, quem, desc)
  q = co_num(q)
  if q then CO.mtxt[q] = { tostring(data or ""), tostring(quem or ""), tostring(desc or "") } end
end

local function co_txt(s) return (tostring(s or ""):gsub("[|\r\n]", " ")) end

-- v132 (relato: "quando o meu amigo carregou, algumas missoes dele foram canceladas"): so o estado da missao era guardado.
-- Faltavam os GRUPOS da missao (caravana escoltada, bandidos, gado, espioes, servos: so existem no PC dele, nao vao no
-- save do host; sem o grupo o jogo base cancela a missao em minutos) e as VARIAVEIS dela (pontos de patrulha ja vistos,
-- impostos, treino...). Agora vai tudo no arquivo de mundo dele, com o personagem (perfil=):
--   m<q> = estado|slots|textos   v<q> = variaveis   g<q>_<k> = grupo (k = 8: slot do alvo; 30...: variavel k)
--   c<q> = companheiro emprestado   mdias = q:dias (tempo ate a missao poder ser oferecida de novo)
-- { missao, 1o reg, ultimo reg, regs que sao grupos } (script_coop_missao_vars_ler / _gravar)
CO.MIS_VARS = { { "scout_waypoints", 10, 15 }, { "collect_taxes", 16, 21 }, { "train_peasants_against_bandits", 22, 23 },
  { "follow_spy", 24, 31, { 30, 31 } }, { "bring_back_runaway_serfs", 32, 36, { 34, 35, 36 } }, { "deliver_wine", 37, 37 },
  { "eliminate_bandits_infesting_village", 38, 39 }, { "deal_with_bandits_at_lords_village", 38, 39 },
  { "kill_local_merchant", 40, 40 }, { "escort_merchant_caravan", 41, 41 }, { "join_faction", 42, 44 } }
CO.MIS_SEM = 999999                                       -- numero de grupo que nunca existe
CO.mPend, CO.mAlvo = {}, {}

function CO.mis_npend() local n = 0; for _ in pairs(CO.mPend) do n = n + 1 end; return n end

function CO.mis_vars(q)
  for _, V in ipairs(CO.MIS_VARS) do if CO.id("ID_quests.py", "qst_" .. V[1]) == q then return V end end
end

-- f() com os registros 10..45 devolvidos depois (os menus do jogo base usam registros nos textos)
function CO.mis_regs(f)
  local R = {}
  for i = 10, 45 do R[i] = game["reg" .. i] end
  local ok, r = pcall(f)
  for i = 10, 45 do if R[i] ~= nil then game["reg" .. i] = R[i] end end
  if not ok then error(r, 0) end
  return r
end

function CO.mis_ler_vars()
  local sc = CO.script("script_coop_missao_vars_ler")
  if not sc then return nil end
  return CO.mis_regs(function()
    if not pcall(game.call_script, sc) then return nil end
    local T = {}
    for i = 10, 44 do T[i] = co_num(game["reg" .. i]) or 0 end
    return T
  end)
end

-- grupo da missao: descricao (igual a dos grupos do mapa) + o que ele estava fazendo
function CO.mis_grupo_txt(id)
  if not id or id <= (rep_max_fixa() or 1e9) or not CO.grupo_existe(id) then return nil end
  local d = CO.esp_descrever(id)
  if not d then return nil end
  local b, _, tx, ty = CO.ler_ia(id)
  local o = -1
  if CO.OBJ[b] then local ok, v = pcall(game.get_party_ai_object, 0, id); o = ok and co_num(v) or -1 end
  return d .. "#" .. b .. "," .. o .. "," .. tx .. "," .. ty
end

function CO.missoes_linhas()
  local L, dias, alvo = {}, {}, {}
  local nq = CO.maxid("ID_quests.py", "qst_")
  local okV, Vs = pcall(CO.mis_ler_vars)
  Vs = okV and Vs or nil
  for q = 0, nq - 1 do
    local ok, ativa = pcall(game.check_quest_active, q)
    if ok and ativa == true then
      local _, suc = pcall(game.check_quest_succeeded, q)
      local _, fal = pcall(game.check_quest_failed, q)
      local S = {}
      for s = 0, 39 do
        local okS, v = pcall(game.quest_get_slot, 0, q, s)
        if okS and co_num(v) and co_num(v) ~= 0 then S[#S + 1] = s .. ":" .. co_num(v) end
        if s == 8 and okS then
          local g = CO.mis_grupo_txt(co_num(v))
          if g then L[#L + 1] = "g" .. q .. "_8=" .. g; alvo[co_num(v)] = true end
        end
      end
      local t = CO.mtxt[q] or {}
      L[#L + 1] = string.format("m%d=%s|%s|%s|%s|%s", q, (suc == true) and "s" or ((fal == true) and "f" or "a"),
                                table.concat(S, ","), co_txt(t[1]), co_txt(t[2]), co_txt(t[3]))
      local V = Vs and CO.mis_vars(q)
      if V then
        local N = {}
        for i = V[2], V[3] do N[#N + 1] = Vs[i] end
        L[#L + 1] = "v" .. q .. "=" .. table.concat(N, ",")
        for _, i in ipairs(V[4] or {}) do
          local g = CO.mis_grupo_txt(Vs[i])
          if g then L[#L + 1] = "g" .. q .. "_" .. i .. "=" .. g; alvo[Vs[i]] = true end
        end
      end
      if q == CO.id("ID_quests.py", "qst_lend_companion") or q == CO.id("ID_quests.py", "qst_lend_surgeon") then
        local okC, h = pcall(game.quest_get_slot, 0, q, 2)          -- slot_quest_target_troop
        h = okC and co_num(h) or 0
        if h > 0 then L[#L + 1] = "c" .. q .. "=" .. table.concat({ h, CO.slot_t(h, 2), CO.slot_t(h, 150), CO.slot_t(h, 151), CO.slot_t(h, 152) }, ",") end
      end
    else
      local okD, d = pcall(game.quest_get_slot, 0, q, 25)           -- slot_quest_dont_give_again_remaining_days
      if okD and (co_num(d) or 0) > 0 then dias[#dias + 1] = q .. ":" .. co_num(d) end
    end
  end
  -- as que ainda esperam o grupo delas voltar ficam no arquivo como estavam
  for _, P in pairs(CO.mPend) do for _, linha in ipairs(P.linhas) do L[#L + 1] = linha end end
  L[#L + 1] = "mdias=" .. table.concat(dias, ",")
  CO.mAlvo = alvo
  return L
end

-- o grupo da missao neste mundo: o mesmo numero, um igual perto de onde estava (o dono do mundo pode ter trocado o
-- numero) ou um novo, com as mesmas tropas no mesmo lugar. nil = nao deu agora
function CO.mis_grupo(txt, usados)
  local corpo, b, o, tx, ty = tostring(txt):match("^(.*)#(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+)$")
  local d = corpo and CO.esp_ler(corpo)
  if not d then return CO.MIS_SEM end
  local maxFixa = rep_max_fixa() or 1e9
  local function serve(id)
    return id > maxFixa and id ~= ghost and not usados[id] and CO.grupo_existe(id) and CO.esp_modelo(id) == d.tpl and CO.esp_lider(id) == d.lider
  end
  if serve(d.id) then return d.id end
  local melhor, md
  for _, e in ipairs(repLista) do
    if serve(e.id) and pcall(game.party_get_position, 0, e.id) then
      local dx, dy = game.pos0.o.x - d.x, game.pos0.o.y - d.y
      local q = dx * dx + dy * dy
      if q < 225 and (not md or q < md) then melhor, md = e.id, q end
    end
  end
  if melhor then return melhor end
  local novo = CO.esp_nascer(d.tpl)
  if not novo then return nil end
  -- (a descricao esta nos meus termos: desfaz a troca de lados que o esp_aplicar faz, como em esp_renumerar)
  d.fac, d.cmd, d.at = CO.tf(d.fac), -1, 0
  d.comp = d.comp:gsub("(%d+)%.", function(t) return CO.tt(tonumber(t)) .. "." end)
  CO.esp_aplicar(novo, d, true)
  pcall(game.party_set_flags, novo, 0x00040000, 1)                -- pf_quest_party
  pcall(game.party_set_position, novo, game.pos.new({ o = vector3.new({ x = d.x, y = d.y, z = 0 }) }))
  b, o = tonumber(b), tonumber(o)
  if b >= 0 then
    if CO.PONTO[b] then
      pcall(game.party_set_ai_behavior, novo, b)
      pcall(game.party_set_ai_target_position, novo, game.pos.new({ o = vector3.new({ x = tonumber(tx) / 100, y = tonumber(ty) / 100, z = 0 }) }))
    elseif CO.OBJ[b] and o >= 0 and o <= maxFixa and CO.grupo_existe(o) then
      pcall(game.party_set_ai_behavior, novo, b)
      pcall(game.party_set_ai_object, novo, o)
    end
  end
  repProxScan = 0
  log("missoes: o grupo " .. d.id .. " (" .. tostring(d.nome) .. ") de uma missao minha voltou ao mapa como " .. novo)
  return novo
end

-- poe a missao no diario. G[k] = numero do grupo k neste mundo
function CO.missao_por(q, P, G)
  local st, slots, t0, t1, t2 = tostring(P.m):match("^(%a)|([^|]*)|([^|]*)|([^|]*)|(.*)$")
  if not st then return false end
  local ok, ativa = pcall(game.check_quest_active, q)
  if ok and ativa == true then return false end
  local S = {}
  for ss, sv in slots:gmatch("(%d+):(%-?%d+)") do S[tonumber(ss)] = tonumber(sv) end
  if G[8] then S[8] = G[8] end
  for s = 0, 39 do pcall(game.quest_set_slot, q, s, S[s] or 0) end      -- os zeros tambem: tinha resto da missao do host
  if t0 ~= "" then pcall(game.add_quest_note_from_sreg, q, 0, t0, 0) end
  if t1 ~= "" then pcall(game.add_quest_note_from_sreg, q, 1, t1, 0) end
  if t2 ~= "" then pcall(game.add_quest_note_from_sreg, q, 2, t2, 0) end
  pcall(game.start_quest, q, S[6] or -1)                                -- slot_quest_giver_troop
  if (S[23] or 0) > 0 and st == "a" then                                -- slot_quest_expiration_days
    pcall(game.add_quest_note_from_sreg, q, 7, TR("Voce tem " .. S[23] .. " dias para terminar esta missao.",
      "You have " .. S[23] .. " days to finish this quest.", "Bu g\195\182revi bitirmek i\195\167in " .. S[23] .. " g\195\188n\195\188n\195\188z var."), 0)
  end
  if st == "s" then pcall(game.succeed_quest, q) elseif st == "f" then pcall(game.fail_quest, q) end
  CO.mtxt[q] = { t0, t1, t2 }
  local V = CO.mis_vars(q)
  local tro = q == CO.id("ID_quests.py", "qst_troublesome_bandits")
  local le, gr = CO.script("script_coop_missao_vars_ler"), CO.script("script_coop_missao_vars_gravar")
  if le and gr and ((V and P.v) or tro) then
    CO.mis_regs(function()
      if not pcall(game.call_script, le) then return end
      if V and P.v then
        local i = V[2]
        for n in P.v:gmatch("%-?%d+") do if i <= V[3] then game["reg" .. i] = tonumber(n); i = i + 1 end end
        for _, k in ipairs(V[4] or {}) do game["reg" .. k] = G[k] or CO.MIS_SEM end
      end
      game.reg45 = tro and 1 or 0          -- 1 = conta de novo os bandidos ja mortos (a conta e a do save do host)
      pcall(game.call_script, gr)
    end)
  end
  local h, occ, d150, d151, d152 = tostring(P.c or ""):match("^(%d+),(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+)$")
  if h and not CO.esp_na_minha(tonumber(h)) then
    for s, v in pairs({ [2] = occ, [150] = d150, [151] = d151, [152] = d152 }) do pcall(game.troop_set_slot, tonumber(h), s, tonumber(v)) end
  end
  for _, id in pairs(G) do if id ~= CO.MIS_SEM then CO.mAlvo[id] = true end end
  return true
end

function CO.missoes_restaurar(w)
  local n, T = 0, {}
  CO.mPend, CO.mPendT = {}, nil
  for k, v in pairs(w) do
    local tp, q, kg = k:match("^([mvcg])(%d+)_?(%d*)$")
    q = tonumber(q or "")
    if q then
      local P = T[q] or { g = {}, linhas = {} }
      T[q] = P
      P.linhas[#P.linhas + 1] = k .. "=" .. v
      if tp == "g" then P.g[tonumber(kg) or 8] = v else P[tp] = v end
    end
  end
  if w.mdias then
    local D = {}
    for q, d in w.mdias:gmatch("(%d+):(%d+)") do D[tonumber(q)] = tonumber(d) end
    for q = 0, CO.maxid("ID_quests.py", "qst_") - 1 do pcall(game.quest_set_slot, q, 25, D[q] or 0) end
  end
  for q, P in pairs(T) do
    if P.m and next(P.g) then CO.mPend[q] = P                -- com grupo: so depois das copias dos grupos do dono
    elseif P.m then
      local ok, r = pcall(CO.missao_por, q, P, {})
      if ok and r then n = n + 1 elseif not ok then log("missoes: erro na missao " .. q .. ": " .. tostring(r)) end
    end
  end
  return n
end

-- missoes com grupo: um grupo novo antes das copias gastaria o numero de um grupo do dono do mundo
function CO.missoes_pendentes(agora)
  if not next(CO.mPend) then return end
  CO.mPendT = CO.mPendT or agora
  if not (CO.E.completoT and #CO.E.falta == 0) and agora - CO.mPendT < 20000 then return end
  if agora - (CO.mPendU or -1e9) < 500 then return end
  CO.mPendU = agora
  local usados = {}
  for id in pairs(CO.mAlvo) do usados[id] = true end
  for q, P in pairs(CO.mPend) do
    P.G, P.n = P.G or {}, (P.n or 0) + 1
    local falta = false
    for k, txt in pairs(P.g) do
      if not P.G[k] then
        local id = CO.mis_grupo(txt, usados)
        if id then P.G[k] = id; usados[id] = true
        elseif P.n >= 10 then P.G[k] = CO.MIS_SEM
        else falta = true end
      end
    end
    if not falta then
      CO.mPend[q] = nil
      local ok, r = pcall(CO.missao_por, q, P, P.G)
      log("missoes: missao " .. q .. " com o grupo dela " .. ((ok and r) and "de volta no diario" or ("NAO voltou: " .. tostring(r))))
    end
    return                                                    -- uma por vez
  end
end

-- um grupo do mapa trocou de numero: as minhas missoes que apontam para ele vao junto
function CO.missoes_renumerar(velho, novo)
  for q = 0, CO.maxid("ID_quests.py", "qst_") - 1 do
    local ok, ativa = pcall(game.check_quest_active, q)
    if ok and ativa == true then
      local okS, v = pcall(game.quest_get_slot, 0, q, 8)
      if okS and v == velho then pcall(game.quest_set_slot, q, 8, novo) end
    end
  end
  if CO.mAlvo[velho] then CO.mAlvo[velho], CO.mAlvo[novo] = nil, true end
end



-- ---------------------------------------------------------------------------------
-- v49: CIDADE, DIALOGO E BATALHA DO OUTRO JOGADOR
-- Quem sai do mapa (cidade/vila/castelo, dialogo/menu com um grupo, batalha) para de mandar posicao; entao, no
-- momento do encontro, o modulo chama coop_encontro/coop_batalha e o Lua grava na hora o ultimo batimento com
-- "|est|tipo:a:b". Ao voltar ao mapa (1,5 s de mapa rodando) o estado some.
-- O outro PC:
--   cidade:C     -> a party do jogador fica anexada a C (some do mapa, aparece na lista da cidade, nao da p/ clicar)
--   dialogo:X    -> o jogador e X ficam parados (X em hold; a IA dele volta igual depois); clicar em um dos dois
--                   mostra um aviso e nao abre nada
--   batalha:X[:Y]-> X parado e a party do jogador "luta" com X (icone e caixa de batalha do jogo, sem baixas:
--                   game_event_simulate_battle ignora); clicar na batalha abre o menu de apoiar um lado (sem acao)
-- ---------------------------------------------------------------------------------
CO.meuEstado, CO.meuEstadoT, CO.ultHB = nil, 0, nil
CO.outro, CO.outroTxt, CO.congelados, CO.congT = nil, nil, {}, 0

local function co_nome_party(id)
  if not (id and id >= 0) then return "?" end
  if not CO.grupo_existe(id) then return "?" end          -- v124: SCRIPT ERROR Invalid Party ID na tela
  if pcall(game.str_store_party_name, 5, id) then return tostring(game.s5) end
  return "?"
end

-- ---------- meu lado ----------
function CO.est_texto()
  local okV, vr = pcall(CO.vila_minha_texto)                -- v116: a vila que eu estou saqueando
  vr = (okV and vr ~= "") and ("|vr|" .. vr) or ""
  local okT, tn = pcall(function() return CO.tn_texto and CO.tn_texto() or "" end)   -- v120: o meu torneio
  local okG, gd = pcall(COOP_GADO.texto)                     -- v121: as minhas manadas
  -- v121: com quem eu falo (o numero do grupo pode ser de OUTRO grupo no outro PC)
  local E = CO.meuEid
  local eid = (E and (CO.meuEstado == "dialogo:" .. E.p or CO.meuEstado == "dialogo:" .. E.p .. ":1")) and ("|eid|" .. E.h) or ""
  local okP, pv = pcall(CO.prov_texto)                       -- v129: ataques a reinos em paz
  return (CO.meuEstado and ("|est|" .. CO.meuEstado) or "") .. eid .. vr .. ((okT and tn) or "") .. ((okG and gd) or "") ..
         ((okP and pv) or "")
end

function CO.estado_enviar()
  CO.hb_escrever()
end

-- v107: "Sair..." e "Esperar aqui" da cidade/castelo (no teste o PC1 nao conseguiu sair de Suno depois do cerco do
-- outro jogador). Solta o meu grupo de batalha/anexo que tenha sobrado e registra o estado. Segundo clique em 20 s:
-- reg0 = 1 = o modulo sai pelo change_screen_map (o change_screen_return do clique anterior nao saiu)
function coop_cidade_sair(centro, esperar)
  game.reg0 = 0
  centro, esperar = co_num(centro) or -1, co_num(esperar) or 0
  local mp = game.const.p_main_party or 0
  local agora = getTime()
  local function num(f, ...)
    local ok, v = pcall(f, 0, ...)
    return ok and co_num(v) or -1
  end
  local op, opC, at = num(game.party_get_battle_opponent, mp), num(game.party_get_battle_opponent, centro),
                      num(game.party_get_attached_to, mp)
  local S = CO.cidSair
  local repetiu = S and S.c == centro and S.e == esperar and agora - S.t < 20000
  log(string.format("cidade: %s %s (meu grupo em batalha com %d, a cidade com %d, anexado a %d)%s",
    (esperar == 1) and "esperar em" or "sair de", co_nome_party(centro), op, opC, at,
    repetiu and "; segundo clique: saindo direto para o mapa" or ""))
  CO.cidSair = { c = centro, e = esperar, t = agora }
  if at >= 0 then pcall(game.party_detach, mp) end
  -- v121: o meu grupo NAO sai da "batalha" aqui. Num encontro o motor sempre o poe "em batalha" com a cidade e encerra
  -- isso sozinho ao fechar o menu (mbMetaMission::endEncounter, tanto no change_screen_return como no
  -- change_screen_map). Sair antes encerrava a mesma batalha DUAS vezes (ver COOP_YAMA.sair)
  if ghost and opC >= 0 and opC == ghost then pcall(COOP_YAMA.sair, ghost) end
  if repetiu then game.reg0 = 1 end
  -- v119d (teste local 15/12): os dois jogadores ficaram presos em Ushkuru (vila): "Deixar..." nao saia. Na vila a
  -- saida vai direto para o mapa ja no 1o clique (nao ha "esperar aqui" nem cerco a manter)
  if CO.eh_vila(centro) and esperar == 0 then game.reg0 = 1 end
end

-- v130: a mensagem que acabou de chegar diz que ele esta NESTA batalha e o mapa ainda nao tratou isso (ou eu ainda
-- estou recebendo o mundo): nao abre o menu do jogo base; no proximo clique abre o de ajudar
function CO.encontro_novo(p1, p2)
  if not CO.conectado then return nil end
  local t = ler("coop_in.txt")
  local meu = CO.mundo_id("join")
  local pm = t and tonumber(t:match("|mid|(%-?%d+)"))
  if t and t ~= CO.inVelho and not (pm and pm > 0 and meu > 0 and pm ~= meu) then
    local base, tipo, a, b = t:match("|est|((%a+):(%-?%d+):?(%-?%d*))")
    if tipo and base ~= CO.outroTxt and (tipo == "batalha" or tipo == "bandidos" or tipo == "covil" or (tipo == "cerco" and b == "2")) then
      a, b = tonumber(a) or -1, tipo == "batalha" and tonumber(b) or -1
      if (a > 0 and (a == p1 or a == p2)) or (b > 0 and (b == p1 or b == p2)) then
        return TR("O outro jogador acabou de entrar nesta batalha. Clique de novo para ajudar.", "The other player has just joined this battle. Click again to help.",
          "Di\196\159er oyuncu bu sava\197\159a az \195\182nce kat\196\177ld\196\177. Yard\196\177m etmek i\195\167in tekrar t\196\177klay\196\177n.")
      end
    end
  end
  if CO.papel == "join" and not ghost and CO.espConT and getTime() - CO.espConT < 15000 then
    return TR("Recebendo o mundo do outro jogador, espere um instante...", "Receiving the other player's world, wait a moment...",
      "Di\196\159er oyuncunun d\195\188nyas\196\177 al\196\177n\196\177yor, biraz bekleyin...")
  end
  return nil
end

-- v127: o grupo e inimigo meu? (a mesma conta que o jogo faz no encontro)
function CO.inimigo_meu(p)
  local okF, f = pcall(game.store_faction_of_party, 0, p)
  local okR, rel = pcall(game.store_relation, 0, okF and f or -1, game.const.fac_player_faction)
  return (okF and okR and co_num(rel) and co_num(rel) < 0) and true or false
end

-- chamado pelo modulo no inicio de todo encontro no mapa. Devolve: 0 normal | 1, aviso | 2, grupo, jogador
function coop_encontro(p1, p2)
  p1, p2 = co_num(p1) or -1, co_num(p2) or -1
  if CO.preso then                                   -- v71: prisioneiro nao interage com ninguem
    return 1, TR("Voce e prisioneiro de " .. tostring(CO.preso.captor) .. " e nao pode fazer nada ate escapar.", "You are a prisoner of " .. tostring(CO.preso.captor) .. " and cannot do anything until you escape.",
      tostring(CO.preso.captor) .. " sizi esir tutuyor; ka\195\167ana kadar hi\195\167bir \197\159ey yapamazs\196\177n\196\177z."), ""
  end
  if CO.carrega then                                 -- v88: PC2 ainda carregando o personagem
    return 1, TR("Carregando seu personagem...", "Loading your character...", "Karakteriniz y\195\188kleniyor..."), ""
  end
  local okX, avisoX = pcall(CO.XJ.encontro, p1, p2)
  if okX and avisoX then return 1, avisoX, "" end
  if COOP_GADO.imagem(p1) then                       -- v121: gado do outro jogador: so ele mexe
    local dono = tostring(ghostNome or TR("outro jogador", "the other player", "di\196\159er oyuncu"))
    return 1, TR("Este gado e de " .. dono .. ".", "This herd belongs to " .. dono .. ".",
      "Bu s\195\188r\195\188n\195\188n sahibi: " .. dono .. "."), ""
  end
  local okG, grude = pcall(CO.grude_encontro_npc, p1, p2)   -- v119c: exercito grudado: invisivel aos NPCs
  if okG and grude then return 1, "", "" end
  local okN, aviso = pcall(CO.encontro_novo, p1, p2)         -- v130
  if okN and aviso then log("encontro: espera (" .. aviso .. ")"); return 1, aviso, "" end
  local okB, r, a, b = pcall(CO.encontro_bloqueio, p1, p2)
  if okB and r and r ~= 0 and r ~= 1 and CO.sou_extra() then return 1, CO.XJ.so_dois(), "" end
  if okB and r == 4 then
    -- v58: menu entre jogadores: o outro PC fica sabendo (e fica perto de mim ate eu terminar)
    CO.meuEstado, CO.meuEstadoT = "dialogo:-2", getTime()
    CO.estado_enviar()
    log("encontro: abri o menu com " .. tostring(b))
    return 4, "", tostring(b or "")
  end
  if okB and r and r ~= 0 then
    log("encontro bloqueado (" .. tostring(r) .. "): " .. tostring(a))
    -- v52: sempre 3 valores validos (um nil virava "SCRIPT ERROR: value at index 3 is not a valid string")
    return r, tostring(a or ""), tostring(b or "")
  end
  pcall(CO.saque_antes_nativo)                       -- v119: encontro (lorde atacando...) durante o meu saque
  if not CO.conectado and not (ultimoStatus and ultimoStatus.role == "host") then return 0 end    -- v130: host sozinho tambem anota
  local F = CO.faixas2()
  local function id_la(p) if ghost and p == ghost then return -2 end return p end   -- -2 = "com voce"
  -- v55: o lugar que eu estou sitiando continua sendo cerco (o jogo me faz "encontrar" o castelo varias vezes)
  local sc = CO.script("script_coop_ler_descanso")
  local sitiando = (sc and pcall(game.call_script, sc)) and co_num(game.reg2) or -1
  if p1 >= 0 and sitiando == p1 then
    CO.meuEstado = "cerco:" .. p1 .. ":1"
  elseif p2 >= 0 then
    CO.meuEstado = "batalha:" .. id_la(p1) .. ":" .. id_la(p2)
  elseif p1 >= F.centroIni and p1 <= F.centroFim then
    -- v54: cidade/castelo/vila EM GUERRA comigo (cerco, saque): fico do lado de FORA, visivel e atacavel
    local c = game.const
    local okF, fac = pcall(game.store_faction_of_party, 0, p1)
    local okR, rel = pcall(game.store_relation, 0, okF and fac or -1, c.fac_player_faction)
    local okR2, rel2 = pcall(game.store_relation, 0, okF and fac or -1, c.fac_player_supporters_faction)
    -- v117b (teste local): o PC2 abria o menu NORMAL de Narra e o outro PC o via do lado de fora, atacavel ("cerco:38"):
    -- a relacao com fac_player_faction estava negativa (ele tinha atacado agricultores), mas o jogo base so usa
    -- fac_player_supporters_faction para tratar a cidade como inimiga. Agora: cidade/castelo = DENTRO (anexado), a nao
    -- ser no cerco de verdade (acima e coop_cerco); "fora" so para VILA inimiga (saque)
    if okF and CO.eh_vila(p1) and ((okR and co_num(rel) and co_num(rel) < 0) or (okR2 and co_num(rel2) and co_num(rel2) < 0)) then
      CO.meuEstado = "cerco:" .. p1
    else
      CO.meuEstado = "cidade:" .. p1
    end
  else
    CO.meuEstado = "dialogo:" .. id_la(p1)
    CO.meuEid = nil
    if p1 > 0 and not (ghost and p1 == ghost) then
      local okE, h = pcall(CO.ident, p1)
      if COOP_GADO.manada(p1) then CO.meuEid = { p = p1, h = -1 }   -- gado: nunca e o mesmo grupo la
      elseif okE and h then
        CO.meuEid = { p = p1, h = h }
        if p1 > 10 and CO.inimigo_meu(p1) then CO.meuEstado = "dialogo:" .. p1 .. ":1" end     -- v127: o outro PC ja mostra a luta
      end
    end
  end
  CO.meuEstadoT = getTime()
  CO.estado_enviar()
  log("encontro: " .. CO.meuEstado .. " (" .. co_nome_party(p1) .. ")")
  return 0
end

-- chamado pelo modulo quando o jogador ataca o grupo do encontro
-- v119: batalha do jogo base (lorde atacou, eu ataquei alguem) durante o meu saque: guardo a vila; de volta ao mapa
-- (CO.meu_estado_tick) o saque volta sozinho em 2 s se venci (CO.saque_pos_batalha)
function CO.saque_antes_nativo()
  if CO.batalha or CO.saqueAntes then return end
  local sc = CO.script("script_coop_ler_descanso")
  if not (sc and pcall(game.call_script, sc)) then return end
  local v = co_num(game.reg3) or 0
  if v < 1 then return end
  CO.saqueAntes = { v = v, t = getTime(), nativo = true }
  log("saque: encontro durante o saque da vila " .. v .. " (se eu vencer, o saque volta sozinho)")
end

function coop_batalha(p)
  p = co_num(p) or -1
  pcall(CO.saque_antes_nativo)
  if not CO.conectado then return 0 end
  CO.meuEstado = "batalha:" .. ((ghost and p == ghost) and -2 or p)
  CO.meuEstadoT = getTime()
  CO.estado_enviar()
  log("encontro: " .. CO.meuEstado .. " (" .. co_nome_party(p) .. ")")
  return 0
end

-- v55: chamado pelo modulo ao comecar um cerco ("Besiege the castle")
function coop_cerco(p)
  p = co_num(p) or -1
  if not CO.conectado or p < 0 then return 0 end
  CO.meuEstado = "cerco:" .. p .. ":1"
  CO.meuEstadoT = getTime()
  CO.estado_enviar()
  log("encontro: sitiando " .. co_nome_party(p))
  return 0
end

-- v56: chamado pelo modulo ao comecar o assalto as muralhas (ai sim vira batalha no outro PC)
function coop_cerco_assalto(p)
  p = co_num(p) or -1
  if not CO.conectado or p < 0 then return 0 end
  CO.meuEstado = "cerco:" .. p .. ":2"
  CO.meuEstadoT = getTime()
  CO.estado_enviar()
  log("encontro: assalto a " .. co_nome_party(p))
  return 0
end

-- v55: chamado pelo modulo ao atacar os bandidos que tomaram uma vila
function coop_vila_bandidos(p)
  p = co_num(p) or -1
  if not CO.conectado or p < 0 then return 0 end
  CO.meuEstado = "bandidos:" .. p
  CO.meuEstadoT = getTime()
  CO.estado_enviar()
  log("encontro: lutando contra os bandidos de " .. co_nome_party(p))
  return 0
end

-- ---------------------------------------------------------------------------------
-- v135: TAREFAS EM DUPLA. covil = "Attack the hideout..."; emboscada = bandidos na cidade a noite; fuga = saida da prisao
-- com o lorde resgatado. Quem esta na tarefa avisa ("covil:grupo", "emboscada:cidade", "fuga:cidade"); o outro clica no
-- lugar da luta no mapa (ou escolhe a opcao no menu da cidade) e so pode AJUDAR. Dai segue como a batalha conjunta.
-- [1] = numero da missao no modulo; [2] = soldados que cada jogador leva, como no jogo base (covil: 6; nas outras: nenhum)
-- ---------------------------------------------------------------------------------
CO.TAREFA = { covil = { 7, 6 }, emboscada = { 8, 0 }, fuga = { 9, 0 } }
CO.TAREFA_M = { [7] = "covil", [8] = "emboscada", [9] = "fuga" }

function CO.tarefa_nome(tipo, p)
  if tipo == "covil" then return co_nome_party(p) end
  if tipo == "fuga" then return TR("Guardas", "Guards", "Muhaf\196\177zlar") end
  return TR("Bandidos", "Bandits", "Haydutlar")
end

-- modulo, a cada 1 s da missao: m = 7, 8 ou 9; p = o covil ou a cidade
function coop_tarefa(m, p)
  local tipo = CO.TAREFA_M[co_num(m) or 0]
  p = co_num(p) or -1
  if not tipo or p < 0 or not CO.con_ver() or not CO.bl_ativo() then return end
  local est = tipo .. ":" .. p
  CO.meuEstadoT = getTime()
  if CO.meuEstado == est then return end
  CO.meuEstado = est
  CO.estado_enviar()
  log("encontro: tarefa: " .. est .. " (" .. co_nome_party(p) .. ")")
end

-- modulo (menu coop_tarefa_saida): reg0 = a missao de onde sai
function coop_tarefa_qual()
  game.reg0 = CO.tarefaM or 0
end

-- modulo (covil, ao sair para a batalha conjunta): n bandidos ainda iam chegar: metade do tipo do covil, metade ladroes
function coop_tarefa_faltam(n)
  n = co_num(n) or 0
  if not CO.conj or n <= 0 then return end
  local ladrao, tipo = game.const.trp_looter, nil
  for tr in pairs(CO.conjVivos or {}) do if tr ~= ladrao then tipo = tr end end
  tipo = tipo or ladrao
  if not tipo then return end
  ladrao = ladrao or tipo
  local a = math.floor(n / 2)
  local L = {}
  if n - a > 0 then L[#L + 1] = ladrao .. "." .. (n - a) end
  if a > 0 then L[#L + 1] = tipo .. "." .. a end
  CO.conj.faltam = table.concat(L, ",")
end

-- posicao de um agente (nil = nao deu para ler)
function CO.tarefa_pos(a)
  if not a or a < 0 or not pcall(game.agent_get_position, 6, a) then return nil end
  local p = game.pos6
  if not (p and p.o) then return nil end
  local okR, r = pcall(function() return p.rot:getRot() end)
  return { x = p.o.x, y = p.o.y, z = p.o.z, g = (okR and r and tonumber(r.z)) or 0 }
end

-- modulo (menus da cidade e do castelo): reg0 = 1: o outro jogador esta numa tarefa NESTE lugar
function coop_cidade_ajuda(p)
  game.reg0 = 0
  p = co_num(p) or -1
  CO.outroMenu = nil
  -- eu voltei ao menu da cidade: a minha tarefa acabou
  local meu = tostring(CO.meuEstado or ""):match("^(%a+):")
  if meu == "emboscada" or meu == "fuga" then
    CO.meuEstado, CO.meuEstadoT = "cidade:" .. p, getTime()
    CO.estado_enviar()
  end
  if p < 0 or CO.preso or not CO.con_ver() or not CO.bl_ativo() then return end
  local t = ler("coop_in.txt")
  local meuM, pm = CO.mundo_id("join"), t and tonumber(t:match("|mid|(%-?%d+)"))
  if not t or t == CO.inVelho or (pm and pm > 0 and meuM > 0 and pm ~= meuM) then return end
  local tipo, a = t:match("|est|(%a+):(%-?%d+)")
  if (tipo == "emboscada" or tipo == "fuga") and tonumber(a) == p then
    CO.outroMenu = { tipo = tipo, a = p, b = -1 }
    game.reg0 = 1
  end
end

local function co_dist2(a, b)
  if not pcall(game.party_get_position, 0, a) then return 1e9 end
  local ax, ay = game.pos0.o.x, game.pos0.o.y
  if not pcall(game.party_get_position, 0, b) then return 1e9 end
  local dx, dy = game.pos0.o.x - ax, game.pos0.o.y - ay
  return dx * dx + dy * dy
end

-- no mapa: o estado acaba depois de 1,5 s de mapa rodando (menos nos casos em que continuo "la")
function CO.meu_estado_tick(agora)
  local mp = game.const.p_main_party
  -- v52: dentro de uma cidade (party anexada a ela)
  local okIn, dentro = pcall(game.party_is_in_any_town, mp)
  if okIn and dentro == true then
    local okT, town = pcall(game.party_get_cur_town, 0, mp)
    town = okT and co_num(town) or nil
    if not (town and town >= 0) then
      local okA, at = pcall(game.party_get_attached_to, 0, mp)
      town = okA and co_num(at) or nil
    end
    if not (town and town >= 0) and CO.meuEstado then town = tonumber(CO.meuEstado:match("^cidade:(%d+)") or "") end
    if town and town >= 0 then
      if CO.meuEstado ~= "cidade:" .. town then
        CO.meuEstado = "cidade:" .. town
        log("encontro: descansando dentro de " .. co_nome_party(town))
      end
      CO.meuEstadoT = agora
      return
    end
  end
  local cidade = CO.meuEstado and tonumber(CO.meuEstado:match("^cidade:(%d+)$") or "")
  local sitio = CO.meuEstado and tonumber(CO.meuEstado:match("^cerco:(%d+):[12]$") or "")
  -- v56: o jogo marca o lugar que eu sitio com slot_center_is_besieged_by = minha party. Enquanto for assim, o cerco
  -- continua (mapa rodando = acampado, nunca no assalto: volta para ":1")
  if sitio then
    local okS, por = pcall(game.party_get_slot, 0, sitio, 54)
    -- v107: e so enquanto estou na porta: no teste o PC2 saiu andando depois do assalto, o jogo ainda nao tinha tirado
    -- a marca (ela sai depois, sozinha) e no PC1 ele ficou "Esperando" ao lado de Suno ate a marca sumir
    if okS and co_num(por) == mp and co_dist2(mp, sitio) < 1.5 * 1.5 then
      if CO.meuEstado ~= "cerco:" .. sitio .. ":1" then
        CO.meuEstado = "cerco:" .. sitio .. ":1"
        log("encontro: acampado no cerco de " .. co_nome_party(sitio))
      end
      CO.meuEstadoT = agora
      return
    end
  end
  if cidade or sitio then
    local sc = CO.script("script_coop_ler_descanso")
    if sc and pcall(game.call_script, sc) then
      -- v53: "esperar" na cidade (e treinar camponeses, coletar impostos): parado na porta, $auto_enter_town = ela
      if cidade and co_num(game.reg0) == cidade and co_dist2(mp, cidade) < 1.5 * 1.5 then
        if not CO.descansoLog then CO.descansoLog = true; log("encontro: esperando na porta de " .. co_nome_party(cidade) .. " (conta como dentro)") end
        CO.meuEstadoT = agora
        return
      end
      -- v55: sitiando ($g_player_besiege_town = ela) e perto: o cerco continua (fico do lado de fora)
      if sitio and co_num(game.reg2) == sitio and co_dist2(mp, sitio) < 1.5 * 1.5 then   -- v107: era 6 (ficava "acampado" andando)
        CO.meuEstado = "cerco:" .. sitio .. ":1"
        CO.meuEstadoT = agora
        return
      end
    end
  end
  CO.descansoLog = nil
  if CO.meuEstado and agora - CO.meuEstadoT > 1500 then
    log("encontro: voltei ao mapa (fim de " .. CO.meuEstado .. ")")
    CO.meuEstado = nil
  end
  -- v119: de volta ao mapa depois de um encontro do jogo base durante o saque: venci -> o saque volta em 2 s
  if not CO.meuEstado and CO.saqueAntes and CO.saqueAntes.nativo and not CO.batalha then
    local sc = CO.script("script_coop_ler_descanso")
    local preso = sc and pcall(game.call_script, sc) and (co_num(game.reg5) or 0) ~= 0
    CO.saque_pos_batalha(preso)
  end
end

-- ---------- lado de quem ve ----------
function CO.congelar(id)
  if not (id and id > 0) or id == ghost or CO.congelados[id] then return end
  local okA, viva = pcall(game.party_is_active, id)
  if not (okA and viva == true) then return end
  -- v127: antes de guardar a ordem, sai da guia e da perseguicao (senao guardava a ordem delas e elas o punham para andar)
  if CO.cacaDono[id] then pcall(CO.caca_soltar, id, "em encontro com o outro jogador") end
  pcall(CO.guia_soltar, id)
  RV.caca[id], RV.cor[id] = nil, nil
  local s = {}
  local okB, b = pcall(game.get_party_ai_behavior, 0, id)
  s.b = okB and co_num(b) or nil
  local okO, o = pcall(game.get_party_ai_object, 0, id)
  s.o = okO and co_num(o) or nil
  if pcall(game.party_get_ai_target_position, 0, id) then s.x, s.y = game.pos0.o.x, game.pos0.o.y end
  local okI, ini = pcall(game.party_get_ai_initiative, 0, id)
  s.ini = okI and co_num(ini) or 100
  CO.congelados[id] = s
  pcall(game.party_set_ai_behavior, id, game.const.ai_bhvr_hold or 0)
  -- v127 (medido no jogo): "parado" com iniciativa 100 anda e ataca quem passa perto em ~1 s; com 0 nao sai do lugar
  pcall(game.party_set_ai_initiative, id, 0)
  -- v119d: a marca vai no SAVE (slot do grupo): se o jogo cair/fechar com o grupo parado, CO.grupos_vigia o solta
  pcall(game.party_set_slot, id, (CO.CONG_SLOT or 914), (s.b or 0) + 1)
  pcall(game.party_set_slot, id, (CO.CONG_SLOT or 914) + 1, (s.o or -1) + 2)
  pcall(game.party_set_slot, id, (CO.CONG_SLOT or 914) + 2, s.ini + 1)
end

function CO.descongelar_todos()
  for id, s in pairs(CO.congelados) do
    local okA, viva = pcall(game.party_is_active, id)
    if okA and viva == true then
      pcall(COOP_YAMA.sair, id)
      if s.o and s.o >= 0 and not CO.grupo_existe(s.o) then s.b, s.o = 0, -1 end   -- v113: alvo antigo sumiu
      if s.b then pcall(game.party_set_ai_behavior, id, s.b) end
      if s.o and s.o >= 0 then pcall(game.party_set_ai_object, id, s.o) end
      if s.x then pcall(game.party_set_ai_target_position, id, game.pos.new({ o = vector3.new({ x = s.x, y = s.y, z = 0 }) })) end
      pcall(game.party_set_ai_initiative, id, s.ini or 100)
      pcall(game.party_set_slot, id, (CO.CONG_SLOT or 914), 0)
      pcall(game.party_set_slot, id, (CO.CONG_SLOT or 914) + 1, 0)
      pcall(game.party_set_slot, id, (CO.CONG_SLOT or 914) + 2, 0)
      CO.ordem_conferir(id, true)                                -- v135
    end
  end
  CO.congelados = {}
end

-- v83: poe o grupo id ao lado de onde o outro jogador esta (posicao que ele mandou) e o mantem parado
function CO.grupo_junto_do_outro(id)
  if not (id and id > 0 and CO.ghPos) then return end
  if CO.eh_centro(id) then return end                    -- v129: na defesa de um cerco a propria CIDADE saia do lugar
  local okA, viva = pcall(game.party_is_active, id)
  if not (okA and viva == true) then return end
  local x, y = CO.ghPos.x + 0.25, CO.ghPos.y
  pcall(game.party_set_position, id, game.pos.new({ o = vector3.new({ x = x, y = y, z = 0 }) }))
  pcall(game.party_set_ai_behavior, id, game.const.ai_bhvr_hold or 0)
  pcall(game.party_set_ai_object, id, -1)
end

-- a party do outro jogador "luta" com alvo: batalha do proprio jogo (icone + caixa), sem baixas aqui
-- (game_event_simulate_battle ignora batalhas dela). Num castelo/cidade isso vira o cerco do jogo.
function CO.ghost_lutar(alvo, dx)
  local okV, vivo = pcall(game.party_is_active, alvo)                -- [yama-1] alvo sumiu: sem batalha
  if not (ghost and okV and vivo == true) then return false end
  local c = game.const
  local fF = c.fac_coop_fantasma
  local okF, fx = pcall(game.store_faction_of_party, 0, alvo)
  if not (fF and okF) then return false end
  if pcall(game.party_get_position, 0, alvo) then
    local x, y = game.pos0.o.x + (dx or 0.05), game.pos0.o.y
    pcall(game.party_set_position, ghost, game.pos.new({ o = vector3.new({ x = x, y = y, z = 0 }) }))
    if atual then atual.x, atual.y = x, y end
  end
  pcall(game.set_relation, fF, fx, -100)
  pcall(game.party_set_faction, ghost, fF)
  pcall(game.party_set_ai_initiative, ghost, 100)
  pcall(game.party_set_aggressiveness, ghost, 15)
  pcall(game.party_set_ai_behavior, ghost, c.ai_bhvr_attack_party or 4)
  pcall(game.party_set_ai_object, ghost, alvo)
  pcall(game.party_set_flags, ghost, c.pf_default_behavior or 0x10000, 1)
  CO.outro.luta = true
  return true
end

-- nome do reino do outro jogador aqui (o lorde trp_coop_outro_jogador esta na faccao do reino dele)
function CO.reino_do_outro()
  local c = game.const
  local Q = c.trp_coop_outro_jogador
  if not Q then return nil, nil end
  local ok, f = pcall(game.store_troop_faction, 0, Q)
  f = ok and co_num(f) or nil
  local S, O = c.fac_player_supporters_faction, c.fac_coop_outro_reino
  if not f then return nil, nil end
  if not ((f >= S and f <= (c.fac_kingdoms_end or 21) - 1) or f == O) then return nil, f end
  game.str_store_faction_name(5, f)
  return tostring(game.s5), f
end

-- v108: o outro jogador preso comigo aparece na aba de prisioneiros do meu grupo: o lorde trp_coop_outro_jogador
-- (nome e rosto dele; heroi = o botao "Falar" aparece). Falar -> "Voce esta livre" -> coop_libertar_jogador.
-- party_force_add_prisoners: entra mesmo sem a pericia de gestao de prisioneiros
function CO.prisioneiro_mostrar(sim)
  local c = game.const
  local mp, Q = c.p_main_party, c.trp_coop_outro_jogador
  if not Q then return end
  local ok, n = pcall(game.party_count_prisoners_of_type, 0, mp, Q)
  n = ok and co_num(n) or 0
  if sim and n == 0 then
    if ghostNome then pcall(game.troop_set_name, Q, ghostNome) end
    if not pcall(game.party_force_add_prisoners, mp, Q, 1) then pcall(game.party_add_prisoners, mp, Q, 1) end
    log("o outro jogador esta na minha aba de prisioneiros")
  elseif not sim and n > 0 then
    pcall(game.party_remove_prisoners, mp, Q, n)
  end
end

-- v108 (dialogo "prisoner_chat"): libertar o outro jogador. Ele e solto do mesmo jeito que no fim das 24 h
function coop_libertar_jogador()
  if not (CO.outro and CO.outro.tipo == "preso" and CO.outro.prisioneiro) then
    CO.prisioneiro_mostrar(false)
    return
  end
  CO.libertouT = getTime()
  CO.ev_enviar("libertar", "")
  CO.prisioneiro_mostrar(false)
  CO.outro.prisioneiro = nil
  -- v119e: co_nomeJ (local) so existe mais abaixo: aqui ela era nil e a mensagem quebrava
  local nome = tostring(ghostNome or TR("O outro jogador", "The other player", "Di\196\159er oyuncu"))
  local msg = TR("Voce libertou " .. nome .. ".", "You set " .. nome .. " free.", "Serbest b\196\177rakt\196\177n\196\177z: " .. nome .. ".")
  pcall(game.display_message, msg, 0xFFAA33)
  pcall(game.display_log_message, msg, 0xFFAA33)
  log("batalha: libertei " .. nome)
end

function CO.outro_liberar()
  if CO.outro and ghost and fantasma_vivo() then
    local c = game.const
    if CO.outro.tipo == "cidade" then
      pcall(game.party_detach, ghost)
      pcall(COOP_YAMA.sair, ghost)                       -- v118c: alguma batalha que o anexo tenha deixado
      if CO.outro.oculto then pcall(game.party_set_flags, ghost, c.pf_disabled or 0x100, 0) end
    elseif CO.outro.oculto then                    -- v71: prisioneiro (escondido) voltou a aparecer
      pcall(game.party_set_flags, ghost, c.pf_disabled or 0x100, 0)
    end
    if CO.outro.prisioneiro then CO.prisioneiro_mostrar(false) end   -- v108
    if CO.outro.luta then
      pcall(COOP_YAMA.sair, ghost)
      pcall(game.party_set_ai_object, ghost, -1)                -- [yama-1] IA nao aponta mais para o alvo
      pcall(game.party_set_faction, ghost, c.fac_neutral)
      pcall(game.party_set_ai_initiative, ghost, 0)
      pcall(game.party_set_flags, ghost, c.pf_default_behavior or 0x10000, 0)
      pcall(game.party_set_ai_behavior, ghost, c.ai_bhvr_hold or 0)
    end
  end
  if CO.outro then
    if CO.outro.bandidos then remover_seguro(CO.outro.bandidos) end
    -- v135: o covil some no fim da tarefa, que pode chegar ANTES deste aviso: ler um grupo removido escrevia
    -- "SCRIPT ERROR: Invalid Party ID" na tela
    if CO.outro.texto and (CO.outro.tipo ~= "covil" or CO.grupo_existe(CO.outro.texto)) then
      -- tira o aviso so se o jogo nao tiver o dele (cerco de verdade da IA / vila saqueada)
      local id = CO.outro.texto
      local okS, sitiante = pcall(game.party_get_slot, 0, id, 54)           -- slot_center_is_besieged_by
      local okV, estado = pcall(game.party_get_slot, 0, id, 35)             -- slot_village_state
      -- v116: em VILA o slot 54 nao e "sitiada por" (fica 0) e o "(Sob cerco)" nunca saia: vila olha so o estado
      local sitiada = okS and co_num(sitiante) and sitiante >= 0 and not CO.eh_vila(id)
      if CO.outro.tipo == "covil" then                                      -- v135: o covil nao tem esses slots
        pcall(game.party_set_extra_text, id, "")
      elseif not sitiada and not (okV and co_num(estado) and estado > 0) then
        pcall(game.party_set_extra_text, id, "")
      end
    end
    log("o outro jogador voltou ao mapa (fim de " .. tostring(CO.outroTxt) .. ")")
  end
  CO.descongelar_todos()
  CO.outro, CO.outroTxt = nil, nil
  CO.ghAI = false
  FANTASMA_OCULTO = nil                    -- v92: (a party ja voltou a aparecer acima)
end

-- est = "tipo:a[:b]" ou nil (no mapa)
function CO.outro_estado(est)
  -- v129: "batalha:p1:p2:inimigo": ja na luta, ele diz qual dos dois e o inimigo (a imagem no mapa nao muda por isso)
  local base, inim = tostring(est or ""):match("^(batalha:%-?%d+:%-?%d+):(%d+)$")
  if base then est = base end
  CO.outroInim = tonumber(inim or "")
  if est == CO.outroTxt then return end
  -- v127: a luta ja aparecia desde o encontro: ao atacar so muda o estado (sem apagar e refazer o icone)
  if est and CO.outro and CO.outro.luta and CO.outro.tipo == "dialogo" and est == "batalha:" .. CO.outro.a then
    CO.outro.tipo, CO.outro.b, CO.outroTxt = "batalha", -1, est
    log("o outro jogador atacou " .. co_nome_party(CO.outro.a))
    return
  end
  CO.outro_liberar()
  if est ~= "preso:-2" then pcall(CO.prisioneiro_mostrar, false) end   -- v108: nao sobra na aba (jogo recarregado)
  if not (est and est:match("^cerco:%d+:[12]$")) then CO.cercoAvisado = nil end   -- v56: o cerco acabou
  if not (est and ghost and fantasma_vivo()) then return end
  local tipo, sa, sb = est:match("^(%a+):(%-?%d+):?(%-?%d*)$")
  if not tipo then return end
  local a, b = tonumber(sa), tonumber(sb or "") or -1
  if a > 0 and not CO.grupo_existe(a) and ((tipo == "dialogo" and CO.outroEid) or tipo == "covil") then       -- v135
    pcall(CO.covil_revelar, a, tipo == "dialogo" and CO.outroEid or nil)
  end
  local c = game.const
  CO.outro, CO.outroTxt = { tipo = tipo, a = a, b = b }, est
  pcall(game.party_set_ai_behavior, ghost, c.ai_bhvr_hold or 0)
  pcall(game.party_set_slot, ghost, CO.VEL_SLOT, 0)
  local nomeJ = tostring(ghostNome or TR("O outro jogador", "The other player", "Di\196\159er oyuncu"))
  if tipo == "cidade" then
    -- v50: vai para o ponto da cidade e anexa (como um lorde la dentro: some do mapa e entra na lista da cidade).
    -- Se o anexo nao pegar, esconde a party (pf_disabled) para ninguem ver nem clicar.
    if pcall(game.party_get_position, 0, a) then
      local x, y = game.pos0.o.x, game.pos0.o.y
      pcall(game.party_set_position, ghost, game.pos.new({ o = vector3.new({ x = x, y = y, z = 0 }) }))
    end
    -- v118c (teste local): anexado a um castelo de reino EM GUERRA com ele (entrou disfarcado / mundos diferentes), o
    -- proprio jogo comecava uma batalha entre o castelo e o fantasma ("BATALHA: Castelo Derchios contra pc2", "em
    -- batalha de cerco" para quem chegava perto). Feudo inimigo do fantasma: nao anexa, so esconde
    local okFg, fg = pcall(game.store_faction_of_party, 0, ghost)
    local okFa, fa = pcall(game.store_faction_of_party, 0, a)
    local okRl, rl = pcall(game.store_relation, 0, okFg and fg or -1, okFa and fa or -1)
    local inimigo = okFg and okFa and okRl and co_num(rl) and co_num(rl) < 0
    local ok, err, at, anexado = true, nil, -1, false
    if inimigo then
      err = "feudo inimigo dele"
    else
      ok, err = pcall(game.party_attach_to_party, ghost, a)
      local okG
      okG, at = pcall(game.party_get_attached_to, 0, ghost)
      anexado = okG and at == a
    end
    if not anexado then
      pcall(game.party_set_flags, ghost, c.pf_disabled or 0x100, 1)
      CO.outro.oculto, FANTASMA_OCULTO = true, ghost
    end
    log("o outro jogador entrou em " .. co_nome_party(a) .. ": " ..
        (anexado and "anexado a cidade" or (inimigo and "feudo inimigo dele: nao anexa (o jogo comecaria uma batalha); party escondida") or
         ("anexo nao pegou (" .. tostring(ok and at or err) .. "): party escondida")))
  elseif tipo == "cerco" and (b == 1 or b == 2) then
    -- v56: sitiando. Acampado (:1): parado na porta, "(Sob cerco)" embaixo do nome e o aviso (como o Ismirala do
    -- jogo). Assalto (:2): batalha de cerco do jogo (icone + caixa). O aviso sai uma vez por cerco.
    local okL = true
    if b == 2 then
      okL = CO.ghost_lutar(a, 0.4)
    elseif pcall(game.party_get_position, 0, a) then
      local x, y = game.pos0.o.x + 0.6, game.pos0.o.y
      pcall(game.party_set_position, ghost, game.pos.new({ o = vector3.new({ x = x, y = y, z = 0 }) }))
      if atual then atual.x, atual.y = x, y end
    end
    pcall(game.party_set_extra_text, a, TR("(Sob cerco)", "(Under siege)", "(Ku\197\159atma alt\196\177nda)"))
    CO.outro.texto = a
    if CO.cercoAvisado == a then
      log("o outro jogador " .. (b == 2 and "atacou as muralhas de " or "voltou a acampar no cerco de ") .. co_nome_party(a))
      return
    end
    CO.cercoAvisado = a
    local nomeC = co_nome_party(a)
    local reino = CO.reino_do_outro()
    local okF, fx = pcall(game.store_faction_of_party, 0, a)
    local pol = CO.politica_ler()
    local meu = (okF and (fx == c.fac_player_supporters_faction or (pol and co_num(pol[1]) and pol[1] > 0 and fx == pol[1])))
    local msg
    if meu then
      msg = TR(nomeJ .. (reino and (" de " .. reino) or "") .. " sitiou " .. nomeC .. ".", nomeJ .. (reino and (" of " .. reino) or "") .. " besieged " .. nomeC .. ".",
      nomeJ .. (reino and (" (" .. reino .. ")") or "") .. " ku\197\159atma ba\197\159latt\196\177: " .. nomeC .. ".")
    else
      msg = TR(reino and (reino .. " sitiou " .. nomeC .. ".") or (nomeC .. " esta sob cerco."), reino and (reino .. " besieged " .. nomeC .. ".") or (nomeC .. " is under siege."),
      reino and (reino .. " ku\197\159atma ba\197\159latt\196\177: " .. nomeC .. ".") or (nomeC .. " ku\197\159atma alt\196\177nda."))
    end
    pcall(game.display_message, msg, 0xFFFFFF)
    log("o outro jogador esta sitiando " .. nomeC .. (okL and "" or " (sem imagem de batalha)") .. " | aviso: " .. msg)
  elseif tipo == "cerco" then
    -- v54: no menu de um lugar inimigo: fica do lado de fora, parado e visivel (nao entra na cidade)
    log("o outro jogador esta do lado de fora de " .. co_nome_party(a) .. " (lugar inimigo)")
  elseif CO.TAREFA[tipo] and not CO.grupo_existe(a) then
    log("o outro jogador esta numa tarefa (" .. est .. ") num lugar que aqui nao existe: fica parado")            -- v135
  elseif tipo == "bandidos" or CO.TAREFA[tipo] then
    -- v55: defendendo uma vila dos bandidos: um grupo "Bandidos" (so imagem) luta com ele na vila
    pcall(game.spawn_around_party, a, c.pt_looters)
    local bid = co_num(game.reg0)
    if bid and bid > 0 then
      CO.outro.bandidos = bid
      pcall(game.party_set_name, bid, (tipo == "fuga") and CO.tarefa_nome(tipo, a) or TR("Bandidos", "Bandits", "Haydutlar"))
      pcall(game.party_set_slot, bid, 909, 7348)
      pcall(game.party_set_ai_initiative, bid, 0)
      pcall(game.party_set_ai_behavior, bid, c.ai_bhvr_hold or 0)
      if pcall(game.party_get_position, 0, a) then
        local x, y = game.pos0.o.x + 0.3, game.pos0.o.y
        pcall(game.party_set_position, bid, game.pos.new({ o = vector3.new({ x = x, y = y, z = 0 }) }))
      end
      CO.ghost_lutar(bid, 0.05)
    end
    if tipo == "fuga" then
      pcall(game.party_set_extra_text, a, TR("(" .. nomeJ .. " fugindo da prisao)", "(" .. nomeJ .. " escaping the prison)", "(" .. nomeJ .. " hapisten ka\195\167\196\177yor)"))
    else
      pcall(game.party_set_extra_text, a, TR("(" .. nomeJ .. " lutando contra bandidos)", "(" .. nomeJ .. " fighting bandits)", "(" .. nomeJ .. " haydutlarla sava\197\159\196\177yor)"))
    end
    CO.outro.texto = a
    if CO.TAREFA[tipo] then                                -- v135: avisa que da para ajudar
      local nomeL = co_nome_party(a)
      pcall(game.display_message, TR(nomeJ .. " esta lutando em " .. nomeL .. ". Clique na luta no mapa para ajudar.",
        nomeJ .. " is fighting at " .. nomeL .. ". Click the fight on the map to help.",
        nomeJ .. " " .. nomeL .. " yerinde sava\197\159\196\177yor. Yard\196\177m etmek i\195\167in haritadaki sava\197\159a t\196\177klay\196\177n."), 0xFFAA33)
    end
    log("o outro jogador esta lutando contra os bandidos de " .. co_nome_party(a))
  elseif tipo == "carregando" then
    -- v88: o PC2 acabou de entrar e ainda esta carregando o personagem (esta no lugar do save): escondido ate terminar
    pcall(game.party_set_flags, ghost, c.pf_disabled or 0x100, 1)
    CO.outro.oculto, FANTASMA_OCULTO = true, ghost
    log("o outro jogador esta carregando o personagem: party dele escondida ate terminar")
  elseif tipo == "preso" then
    -- v71: ele e meu prisioneiro: a party dele some do mapa (vai junto comigo) ate ele escapar
    pcall(game.party_set_flags, ghost, c.pf_disabled or 0x100, 1)
    CO.outro.oculto, FANTASMA_OCULTO = true, ghost
    if a == -2 then                           -- v108: preso comigo: aparece na aba de prisioneiros
      CO.outro.prisioneiro = true
      CO.prisioneiro_mostrar(true)
    end
    log("o outro jogador " .. ((a == -2) and "e meu prisioneiro" or "esta preso") .. ": party dele escondida")
  elseif tipo == "dialogo" and a > 0 and CO.outroEid and (not CO.grupo_existe(a) or CO.ident(a) ~= CO.outroEid) then
    -- v121: aqui o numero a nao existe ou e de OUTRO grupo (gado, grupo criado so la): antes esse outro grupo era puxado
    -- para o lado dele ("o gado roubado aparece como outra coisa"). So a party dele fica parada
    CO.outro.a = 0
    log("o outro jogador esta com um grupo que so existe no mundo dele (" .. a .. "): fica parado")
  elseif tipo == "dialogo" then
    CO.congelar(a)
    if a <= 0 and getTime() < (CO.livreAte or 0) then
      log("o outro jogador ainda esta no encontro comigo, mas eu fugi: sigo livre")
    elseif a <= 0 then
      CO.outro.restrito = true                -- v58: ele abriu o menu comigo: fico preso perto dele
      log("o outro jogador abriu um encontro comigo: fico perto dele ate ele terminar")
    else
      -- v83: qualquer grupo (lorde, bandido, caravana...) vem para o lado do outro jogador e fica parado. Antes so
      -- parava onde estava NESTE mapa, que podia ser longe de onde o outro jogador o encontrou (teste 22:23,
      -- Desertores andando longe de rick no PC2).
      CO.grupo_junto_do_outro(a)
      if b == 1 then
        local okL = CO.ghost_lutar(a, 0.05)
        log("o outro jogador encontrou o inimigo " .. co_nome_party(a) .. ": travado" .. (okL and ", com o icone de luta" or " (sem icone)"))
        return
      end
      log("o outro jogador esta falando com " .. co_nome_party(a) .. ": os dois ficam parados, lado a lado")
    end
  elseif tipo == "batalha" and a > 0 and not CO.grupo_existe(a) then
    log("o outro jogador esta em batalha com um grupo que aqui ja nao existe (" .. a .. ")")     -- v124
  elseif tipo == "batalha" then
    CO.congelar(a); CO.congelar(b)
    CO.grupo_junto_do_outro(a); CO.grupo_junto_do_outro(b)   -- v83: a batalha acontece onde ELE esta
    if a > 0 then
      local alvo = CO.outro_lados(CO.outro) or a             -- v129: o inimigo dele (podia ser o segundo grupo)
      local okL = CO.ghost_lutar(alvo, 0.05)
      log("o outro jogador esta em batalha com " .. co_nome_party(alvo) .. (okL and "" or " (sem imagem de batalha)"))
    end
  end
end

-- enquanto dura: os grupos parados continuam parados (outros codigos mexem na IA deles)
function CO.outro_tick(agora)
  if not CO.outro or agora - CO.congT < 200 then return end
  CO.congT = agora
  local hold = game.const.ai_bhvr_hold or 0
  for id in pairs(CO.congelados) do
    if not CO.grupo_existe(id) then
      CO.congelados[id] = nil                                    -- v120g: grupo que sumiu (SCRIPT ERROR na tela)
    else
      local okB, b = pcall(game.get_party_ai_behavior, 0, id)
      if okB and b ~= hold then pcall(game.party_set_ai_behavior, id, hold) end
      local okI, ini = pcall(game.party_get_ai_initiative, 0, id)
      if okI and co_num(ini) ~= 0 then pcall(game.party_set_ai_initiative, id, 0) end          -- v127
    end
  end
end

-- v53: o "piscar" preto e o jogo abrindo a tela do encontro e o bloqueio fechando na hora. Para nao chegar a abrir:
-- se eu estou indo para quem esta ocupado (o outro jogador em dialogo ou o grupo com ele), paro perto e aviso.
function CO.evitar_encontro(agora)
  if not (ghost and CO.outro and CO.outro.tipo == "dialogo") or CO.outro.restrito then return end
  local mp = game.const.p_main_party
  local okO, o = pcall(game.get_party_ai_object, 0, mp)
  o = okO and co_num(o) or -1
  if not (o >= 0 and (o == ghost or o == CO.outro.a)) then return end
  if co_dist2(mp, o) > 2.0 * 2.0 then return end
  pcall(game.party_set_ai_behavior, mp, game.const.ai_bhvr_hold or 0)
  pcall(game.party_set_ai_object, mp, -1)
  if agora - (CO.evitarT or -1e9) > 3000 then
    CO.evitarT = agora
    local nomeA = (CO.outro.a and CO.outro.a > 0) and co_nome_party(CO.outro.a) or nil
    local msg = TR("Nao e possivel interagir com " .. tostring(ghostNome or "o outro jogador") .. (nomeA and (" ou " .. nomeA) or "") .. " neste momento.", "You cannot interact with " .. tostring(ghostNome or "the other player") .. (nomeA and (" or " .. nomeA) or "") .. " right now.",
      "\197\158u anda etkile\197\159ime ge\195\167emezsiniz: " .. tostring(ghostNome or "di\196\159er oyuncu") .. (nomeA and (" veya " .. nomeA) or "") .. ".")
    pcall(game.display_message, msg, 0xFFAA33)
    log("encontro evitado antes de abrir: " .. msg)
  end
end

function CO.eh_centro(id)
  local c = game.const
  return id and c.p_town_1 and c.p_salt_mine and id >= c.p_town_1 and id < c.p_salt_mine or false
end

-- v129: somos do MESMO reino (rei e vassalo, ou vassalos do mesmo rei)? Aliados so podem ajudar um ao outro
function CO.aliados()
  local pol, Q = CO.politica_ler(), game.const.trp_coop_outro_jogador
  local k = pol and co_num(pol[1]) or 0
  if not Q or k <= 0 then return false end
  local okQ, fq = pcall(game.store_troop_faction, 0, Q)
  return okQ and co_num(fq) == k
end

-- v129: batalha dele com dois grupos ("batalha:p1:p2"): quem e o inimigo dele e quem esta do lado dele. Antes o inimigo
-- era sempre p1, e na defesa de um cerco p1 e a cidade que ele defende. Na luta ele mesmo diz (CO.outroInim); antes
-- disso, vale a relacao do reino dele com cada um
function CO.outro_lados(o)
  local a, b = o.a or -1, o.b or -1
  if o.tipo ~= "batalha" or b <= 0 then return a > 0 and a or nil, nil end
  if a <= 0 then return b, nil end
  if CO.outroInim == a then return a, b elseif CO.outroInim == b then return b, a end
  local okQ, fq = pcall(game.store_troop_faction, 0, game.const.trp_coop_outro_jogador or 0)
  local function rel(p)
    local okF, f = pcall(game.store_faction_of_party, 0, p)
    if okF and okQ and f == fq then return 100 end
    local okR, r = pcall(game.store_relation, 0, okQ and fq or -1, okF and f or -1)
    return okR and co_num(r) or 0
  end
  if rel(b) < 0 and rel(a) >= 0 then return b, a end
  return a, b
end

-- o MEU jogador tenta encontrar o outro jogador (ou quem esta com ele)
-- 1 = so aviso | 2 = menu de apoiar um lado (s10 = o outro lado, s11 = o jogador)
function CO.encontro_bloqueio(p1, p2)
  -- v58: encontro com o outro JOGADOR: menu proprio (4) quando ele esta livre, me abordou, ou esta acampado em cerco
  if ghost and p1 == ghost and p2 < 0 and (not CO.outro or CO.outro.restrito or CO.outro.tipo == "cerco") then
    return 4, "", tostring(ghostNome or TR("o outro jogador", "the other player", "di\196\159er oyuncu"))
  end
  -- v58: ele me abordou: enquanto isso nao posso interagir com mais ninguem
  if CO.outro and CO.outro.restrito and p1 ~= ghost then
    return 1, TR(tostring(ghostNome or "O outro jogador") .. " esta interagindo com voce, espere antes de interagir com outras tropas.", tostring(ghostNome or "The other player") .. " is interacting with you; wait before interacting with other troops.",
      tostring(ghostNome or "Di\196\159er oyuncu") .. " sizinle etkile\197\159imde; ba\197\159ka birliklerle etkile\197\159ime ge\195\167meden \195\182nce bekleyin.")
  end
  if not (ghost and CO.outro) then return 0 end
  local o = CO.outro
  local env = { [ghost] = true }
  if o.a and o.a > 0 then env[o.a] = true end
  if o.b and o.b > 0 then env[o.b] = true end
  if o.bandidos then env[o.bandidos] = true end
  if not (env[p1] or env[p2]) then return 0 end
  local nomeJ = ghostNome or TR("o outro jogador", "the other player", "di\196\159er oyuncu")
  local nomeA = (o.a and o.a > 0) and co_nome_party(o.a) or nil
  -- v57: se o alvo dele e do MEU reino/faccao, nao tem "apoiar o jogador": so lutar contra (3)
  local function contra_mim(id)
    if not (id and id > 0) then return false end
    local okF, fx = pcall(game.store_faction_of_party, 0, id)
    if not okF then return false end
    if fx == game.const.fac_player_supporters_faction then return true end
    local pol = CO.politica_ler()
    return pol ~= nil and co_num(pol[1]) ~= nil and pol[1] > 0 and fx == pol[1]
  end
  -- v129: aliados: so ajudar (5), sempre. Senao: 3 = so contra (o inimigo dele e do meu reino); 5 = so ajudar (quem luta
  -- ao lado dele e do meu reino); 2 = os dois lados
  local aliados = CO.aliados()
  if CO.TAREFA[o.tipo] then
    -- v135: tarefa dele: so da para ajudar. Na cidade, clicar NELA continua entrando nela (a opcao esta no menu)
    if o.tipo ~= "covil" and p1 == o.a and p2 ~= ghost and not (o.bandidos and p2 == o.bandidos) then return 0 end
    return 5, CO.tarefa_nome(o.tipo, o.a), nomeJ
  end
  if o.tipo == "batalha" then
    local inim, alia = CO.outro_lados(o)
    nomeA = inim and co_nome_party(inim) or nomeA
    if aliados then return 5, nomeA or "?", nomeJ end
    if contra_mim(inim) then return 3, nomeA or "?", nomeJ end
    return contra_mim(alia) and 5 or 2, nomeA or "?", nomeJ
  end
  if aliados and o.tipo == "cerco" and o.b == 2 then return 5, nomeA or "?", nomeJ end
  -- v57: cerco so vira batalha no assalto (:2). Acampado (:1) a cidade funciona normal (entrar, sair, menus)
  -- v116: saque de VILA: so da para apoiar quem saqueia se os dois estao em paz (sem guerra entre os reinos)
  if o.tipo == "cerco" and o.b == 2 and CO.eh_vila(o.a) and not contra_mim(o.a) and not CO.jogadores_em_paz() then
    return 3, nomeA or "?", nomeJ
  end
  if o.tipo == "cerco" and o.b == 2 then return contra_mim(o.a) and 3 or 2, nomeA or "?", nomeJ end
  if o.tipo == "cerco" then return 0 end
  if o.tipo == "bandidos" then return aliados and 5 or 2, TR("os bandidos", "the bandits", "haydutlar"), nomeJ end
  if o.tipo == "dialogo" then
    return 1, TR("Nao e possivel interagir com " .. nomeJ .. (nomeA and (" ou " .. nomeA) or "") .. " neste momento.", "You cannot interact with " .. nomeJ .. (nomeA and (" or " .. nomeA) or "") .. " right now.",
      "\197\158u anda etkile\197\159ime ge\195\167emezsiniz: " .. nomeJ .. (nomeA and (" veya " .. nomeA) or "") .. ".")
  end
  return 0
end

-- ---------------------------------------------------------------------------------
-- v58: ENCONTRO ENTRE JOGADORES (menu proprio) e EVENTOS entre os PCs
-- Evento = "|ev|id|tipo|dados" no batimento (fica ~20 s; quem recebe trata cada id uma vez). Quem esta num menu nao
-- roda o mapa: o evento e gravado na hora (CO.ultHB + estado + evento). Quem espera resposta fica na presentation
-- coop_espera, que a cada quadro chama coop_espera_tick (le o coop_in.txt direto).
-- Quem e abordado (o outro jogador abriu o menu comigo) fica preso num circulo em volta dele e os grupos perto ficam
-- parados (ninguem o ataca); so pode interagir com o proprio jogador que o abordou.
-- ---------------------------------------------------------------------------------
CO.ev, CO.evUlt, CO.espera, CO.esperaT, CO.outroCap = nil, nil, nil, 0, nil
CO.RAIO_PRESO = 1.2

function CO.ev_texto()
  if CO.ev and getTime() - CO.ev.t < 20000 then return "|ev|" .. CO.ev.id .. "|" .. CO.ev.tipo .. "|" .. CO.ev.dados end
  return ""
end

function CO.hb_escrever()
  -- v130: entrei numa batalha/menu antes de alguem conectar: o batimento fica pronto (o auxiliar o manda na conexao)
  if (not CO.ultHB or not CO.conectado) and ultimoStatus and ultimoStatus.role == "host" and ultimaData and constantes_ok() then
    local mp = game.const.p_main_party
    local ok, hb = pcall(function()
      game.party_get_position(0, mp)
      return CO.hb_montar(string.format("pos|%.2f|%.2f|%d", game.pos0.o.x, game.pos0.o.y, game.party_get_num_companions(0, mp) or 1),
        getTime(), ultimaData, "host")
    end)
    if ok then CO.ultHB = hb else aviso_unico("hbm", "batimento: erro ao montar fora do mapa: " .. tostring(hb)) end
  end
  if CO.ultHB then escrever("coop_out.txt", CO.ultHB .. CO.est_texto() .. CO.ev_texto()) end
end

function CO.ev_enviar(tipo, dados)
  if CO.sou_extra() then
    pcall(game.display_message, CO.XJ.so_dois(), 0xFFAA33)
    log("evento nao enviado (sou o jogador " .. CO.meu_pid() .. "): " .. tostring(tipo))
    return
  end
  CO.ev = { id = tostring(math.floor(getTime())), tipo = tipo, dados = tostring(dados or ""), t = getTime() }
  CO.hb_escrever()
  log("evento enviado ao outro jogador: " .. tipo .. " " .. CO.ev.dados)
end

-- evento novo vindo do outro PC (nil se nao ha ou ja foi tratado). aceita(tipo) decide se consome agora.
function CO.ev_ler(t, aceita)
  if not t then return nil end
  local id, tipo, dados = t:match("|ev|(%d+)|([%a_]+)|([^|\r\n]*)")
  -- v77: sem o \r\n do fim da linha. Antes o "aceito" chegava como "1\r\n" (~= "1"): quem desafiou entendia
  -- RECUSA e o duelo nunca comecava; o "pvpres_ok" tambem nunca batia com o id (o PC1 reenviava sempre)
  dados = dados and (dados:gsub("^%s+", ""):gsub("%s+$", "")) or dados
  if not id or id == CO.evUlt then return nil end
  if aceita and not aceita(tipo) then return nil end
  CO.evUlt = id
  log("evento recebido do outro jogador: " .. tipo .. " " .. tostring(dados))
  return tipo, dados
end

local function co_nomeJ() return tostring(ghostNome or TR("O outro jogador", "The other player", "Di\196\159er oyuncu")) end

-- v90: os dois jogos precisam estar no MESMO modulo ("warband_coop" ou "Warband Coop (Steam Workshop)"): o servidor da
-- batalha usa o modulo do host e o jogo do outro, num modulo diferente, para numa caixa "mudar de modulo?". O auxiliar
-- troca os nomes e informa modok=0 no coop_status.txt. true = diferente (avisa e a batalha nao comeca)
function CO.modulo_diferente()
  local st = ultimoStatus
  if not (st and st.modok == "0") then return false end
  pcall(game.display_message, TR("A batalha nao pode comecar: os dois jogadores precisam abrir o MESMO modulo no launcher do WSE2 (voce: " ..
        tostring(st.mod) .. "; o outro jogador: " .. tostring(st.peermod) .. ").",
        "The battle cannot start: both players must open the SAME module in the WSE2 launcher (you: " ..
        tostring(st.mod) .. "; the other player: " .. tostring(st.peermod) .. ").",
      "Sava\197\159 ba\197\159layam\196\177yor: iki oyuncu da WSE2 ba\197\159lat\196\177c\196\177s\196\177nda AYNI mod\195\188l\195\188 a\195\167mal\196\177 (siz: " ..
        tostring(st.mod) .. "; di\196\159er oyuncu: " .. tostring(st.peermod) .. ")."), 0xFF6666)
  log("batalha recusada: modulos diferentes (" .. tostring(st.mod) .. " / " .. tostring(st.peermod) .. ")")
  return true
end

-- ---------- quem abriu o menu ----------
function coop_duelo_convidar()
  if CO.modulo_diferente() then return end              -- v90
  CO.espera, CO.esperaT, CO.esperaResp = "duelo", getTime(), nil
  CO.ev_enviar("duelo", "")
  pcall(game.display_message, TR("Esperando " .. co_nomeJ() .. " responder ao duelo...", "Waiting for " .. co_nomeJ() .. " to answer the duel...",
      "D\195\188ello cevab\196\177 bekleniyor: " .. co_nomeJ() .. "..."), 0xFFAA33)   -- v76
  game.s12 = TR("Esperando " .. co_nomeJ() .. " concordar com o duelo...", "Waiting for " .. co_nomeJ() .. " to accept the duel...",
      "D\195\188elloyu kabul etmesi bekleniyor: " .. co_nomeJ() .. "...")
end

function coop_ataque_enviar()
  if CO.modulo_diferente() then return end              -- v90 (sem CO.espera a tela de espera fecha sozinha)
  CO.espera, CO.esperaT, CO.esperaResp = "ataque", getTime(), nil
  CO.batalhaTam = 150                                 -- v81: quem foi atacado escolhe; chega na resposta "lutar:N"
  CO.ev_enviar("ataque", "")
  game.s12 = TR("As tropas de " .. co_nomeJ() .. " estao se preparando...", co_nomeJ() .. "'s troops are getting ready...", co_nomeJ() .. " birliklerini haz\196\177rl\196\177yor...")
end

function coop_espera_cancelar()
  if CO.espera == "tn" then                             -- v120: desisti de entrar no torneio do outro jogador
    CO.tn, CO.espera = nil, nil
    CO.hb_escrever()
    log("torneio: desisti de entrar no torneio de " .. co_nomeJ())
    return
  end
  if CO.espera == "vilaS" then                          -- v119: nao quis esperar o exercito dele: saqueio sozinho
    CO.espera = nil
    local V = CO.vilaDiv
    if V and V.papel == "saqueador" then V.fase = "decidir"; coop_vila_decidir(0) end
    return
  end
  if CO.espera == "vila" then                           -- v116: desisti de esperar a divisao do saque
    if CO.vilaDiv then CO.ev_enviar("vila_sair", CO.vilaDiv.v) end
    CO.vilaDiv, CO.espera, CO.esperaResp = nil, nil, nil
    return
  end
  if CO.espera then CO.ev_enviar("cancelar", CO.espera) end
  if CO.espera == "ajuda" then CO.conj = nil end         -- v83
  if CO.espera == "vas" then CO.vas.pedi = nil end       -- v122: uma resposta que ja vinha a caminho nao vale mais
  CO.espera, CO.esperaResp = nil, nil
end

-- ---------- v81: quem foi atacado (ou convidado para duelo) ----------
-- CO.atacado = { tipo = "ataque" | "duelo", cancelado = bool } enquanto as telas de resposta estao abertas.
-- Se quem atacou cancelar a espera (ou ela vencer), chega o evento "cancelar": a vigia (prsnt_coop_vigia) fecha
-- as telas e uma resposta dada depois disso nao leva ninguem para a batalha.
CO.atacado = nil

function CO.atacado_cancelou()
  if not CO.atacado then return false end
  if not CO.atacado.cancelado then
    local tipo = CO.ev_ler(ler("coop_in.txt"), function(tp) return tp == "cancelar" end)
    if tipo == "cancelar" then CO.atacado.cancelado = true end
  end
  if not CO.atacado.cancelado then return false end
  local oque = (CO.atacado.tipo == "vas") and TR("da proposta", "the proposal", "teklif") or
               (CO.atacado.tipo == "duelo") and TR("do duelo", "the duel", "d\195\188ello") or TR("do ataque", "the attack", "sald\196\177r\196\177")
  pcall(game.display_message, co_nomeJ() .. TR(" desistiu ", " called off ", " vazge\195\167ti: ") .. oque .. ".", 0xFFAA33)
  log("batalha: " .. co_nomeJ() .. " cancelou (" .. tostring(CO.atacado.tipo) .. "); fechei a tela de resposta")
  CO.atacado = nil
  return true
end

-- reg0 = 1: fechar a vigia (ja respondi); reg0 = 2: ele desistiu (fechar a tela e voltar ao mapa)
function coop_vigia_tick()
  game.reg0 = 0
  if CO.atacado and CO.atacado.tipo == "vila" then
    -- v116c: decisao de dividir o saque: se quem ajudou foi embora, a tela fecha e eu saqueio sozinho
    local V = CO.vilaDiv
    local tipo, dados = CO.ev_ler(ler("coop_in.txt"), function(tp) return tp == "vila_sair" end)
    if V and tipo == "vila_sair" and tonumber(dados) == V.v then V.saiu = true end
    if not V then CO.atacado, game.reg0 = nil, 1; return end
    if V.saiu then
      game.str_store_party_name(5, V.v)
      local vila = tostring(game.s5)
      pcall(game.display_message, TR(co_nomeJ() .. " foi embora: voce saqueia " .. vila .. " sozinho.", co_nomeJ() .. " left: you loot " .. vila .. " alone.",
        co_nomeJ() .. " gitti: " .. vila .. " k\195\182y\195\188n\195\188 tek ba\197\159\196\177n\196\177za ya\196\159mal\196\177yorsunuz."), 0xFFAA33)
      log("saque em dupla: " .. co_nomeJ() .. " foi embora; fechei a decisao e saqueio sozinho")
      CO.vilaRetomar = { v = V.v, t = getTime(), novo = true }
      CO.vilaDiv, CO.atacado, game.reg0 = nil, nil, 2
    end
    return
  end
  -- v100: indo para (ou ja dentro de) uma batalha: reg0 = 3 so fecha a vigia. Com 1 ela pulava para o menu de
  -- volta ao mapa e, no host, isso fechava a batalha que tinha acabado de abrir (teste das 19:21)
  if CO.batalha then game.reg0 = 3; return end
  if not CO.atacado then game.reg0 = 1; return end
  if CO.atacado_cancelou() then game.reg0 = 2 end
end

-- ---------------------------------------------------------------------------------
-- v83: BATALHA CONJUNTA. Um jogador (F) luta contra um grupo NPC (N) numa batalha do jogo base; o outro (H) clica
-- na batalha no mapa e escolhe um lado:
--   H: coop_apoiar -> evento "ajuda" ("npc:N" ou "jog:N") e a tela de espera.
--   F: a cada 1 s da batalha (coop_missao_tick) le o pedido e termina a batalha (as baixas ate ali ficam). Na tela
--      do fim (battle_debrief) coop_conj_pos_missao responde "ajuda_r ok;tam;tropas de N;minhas tropas" e vai para
--      a batalha ("Carregando batalha..."). Tamanho = o da opcao de quem comecou a batalha (F).
--   H: com a resposta, deixa N aqui com as tropas que sobraram la e vai tambem.
-- O host (PC1) escreve os dados do servidor com o lado 2 = N e o time de cada lado (CO.conj).
-- ---------------------------------------------------------------------------------
function CO.meu_lado()
  return (ultimoStatus and ultimoStatus.role == "join") and 1 or 0
end

-- v132 (relato: "o lorde que estava na batalha some quando o outro jogador entra"): H, ao entrar: lordes do MEU mapa que
-- estao na batalha dele ou chegando nela: "numero.identidade.f" (f = 1: a IA ja ia para esta luta). O mapa de F esta
-- parado desde que a luta dele comecou; o meu continuou andando, entao sou eu quem sabe quem chegou
function CO.conj_perto(npc)
  local L, vi, c = {}, {}, game.const
  if not ghost then return "" end
  local okN, noite = pcall(game.is_currently_night)
  local raio = (okN and noite == true) and 3 or 5                 -- como script_let_nearby_parties_join_current_battle
  local function ver(id)
    if vi[id] or id == ghost or id == npc or id == c.p_main_party or CO.eh_centro(id) or not CO.grupo_existe(id) then return end
    vi[id] = true
    if CO.slot_g(id, 0) ~= 13 or #L >= 8 then return end          -- spt_kingdom_hero_party
    local okA, at = pcall(game.party_get_attached_to, 0, id)
    at = okA and co_num(at) or -1
    local okO, op = pcall(game.party_get_battle_opponent, 0, id)
    op = okO and co_num(op) or -1
    local junto = at > 0 and (at == ghost or at == npc)
    if (at > 0 and not junto) or (op >= 0 and op ~= ghost and op ~= npc and not junto) then return end
    local _, b = pcall(game.get_party_ai_behavior, 0, id)
    b = co_num(b)
    if not junto and (b == (c.ai_bhvr_avoid_party or 5) or b == (c.ai_bhvr_in_town or 8)) then return end
    local okI, o = pcall(game.get_party_ai_object, 0, id)
    local vai = junto or op >= 0 or (okI and CO.OBJ[b] and (o == ghost or o == npc)) or
                getTime() - ((CO.fsaT or {})[id] or -1e9) < 30000
    local okD, d = pcall(game.store_distance_to_party_from_party, 0, id, ghost)
    d = okD and tonumber(d) or 99
    if not junto and d >= (vai and 8 or raio) then return end
    if CO.pilhas(id, true) == "" then return end
    L[#L + 1] = id .. "." .. CO.ident(id) .. "." .. (vai and 1 or 0)
  end
  for _, g in ipairs(CO.conj_grupos(npc)) do ver(g) end
  for _, g in ipairs(CO.conj_grupos(ghost)) do ver(g) end
  for _, e in ipairs(repLista) do ver(e.id) end
  return table.concat(L, ",")
end

-- F: lado de cada lorde que H viu, com a regra do jogo base (script_let_nearby_parties_join_current_battle): amigo meu e
-- inimigo do meu inimigo = comigo; o contrario = com ele. Num cerco so entra quem ja ia para a luta. usados = grupos que
-- ja estao na batalha. Devolve grupos meus, grupos dele
function CO.conj_lordes(C, usados)
  local A, N, c = {}, {}, game.const
  if C.estado == "bandidos" or CO.TAREFA[C.estado] then return A, N end
  local fm = c.fac_player_supporters_faction
  local pol = CO.politica_ler()
  local reino = pol and co_num(pol[1]) or 0
  local okN, fn = pcall(game.store_faction_of_party, 0, C.npc)
  local function rel(a, b)
    if a == b then return 100 end
    local ok, r = pcall(game.store_relation, 0, a, b)
    return ok and co_num(r) or 0
  end
  for sid, h, f in tostring(C.perto or ""):gmatch("(%d+)%.(%-?%d+)%.([01])") do
    local id = tonumber(sid)
    if okN and not usados[id] and id ~= c.p_main_party and id ~= ghost and not CO.eh_centro(id) and CO.grupo_existe(id) and
       tostring(CO.ident(id)) == h and CO.pilhas(id, true) ~= "" and (C.estado ~= "cerco" or f == "1") then
      usados[id] = true
      local okF, fg = pcall(game.store_faction_of_party, 0, id)
      fg = okF and co_num(fg) or -1
      local rj, rn = (reino > 0 and fg == reino) and 100 or rel(fg, fm), rel(fg, fn)
      if rj < 0 and rn > 0 then N[#N + 1] = id
      elseif rj > 0 and rn < 0 then
        local sc, l, gosta = CO.script("script_troop_get_player_relation"), CO.esp_lider(id), 0
        if sc and l >= 0 and pcall(game.call_script, sc, l) then gosta = co_num(game.reg0) or 0 end
        if gosta >= 0 then A[#A + 1] = id end                      -- (no jogo base quem nao gosta de mim nao ajuda)
      end
      log("batalha conjunta: " .. co_nome_party(id) .. " estava chegando: relacao comigo " .. rj .. ", com o inimigo " .. rn)
    end
  end
  for _, id in ipairs(A) do
    local n = co_nome_party(id)
    pcall(game.display_message, TR(n .. " entrou na batalha do seu lado!", n .. " joined the battle on your side!",
      n .. " sava\197\159a sizin taraf\196\177n\196\177zda kat\196\177ld\196\177!"), 0x66CC66)
  end
  for _, id in ipairs(N) do
    local n = co_nome_party(id)
    pcall(game.display_message, TR(n .. " entrou na batalha contra voce!", n .. " joined the battle against you!",
      n .. " sava\197\159a size kar\197\159\196\177 kat\196\177ld\196\177!"), 0xFF6666)
  end
  return A, N
end

-- H: v = 1 apoiar o grupo NPC; 0 apoiar o outro jogador. reg0 = 1: abrir a espera (s12 = texto)
function coop_apoiar(v)
  game.reg0 = 0
  if CO.modulo_diferente() then return end              -- v90
  -- v85: batalha no campo, assalto a muralhas/saque de vila (cerco:X:2) ou bandidos numa vila
  local o = CO.outro
  if co_num(v) == 2 then o = CO.outroMenu end                                           -- v135: pela opcao do menu da cidade
  local tarefa = o and CO.TAREFA[o.tipo] and true or false
  if tarefa and co_num(v) == 1 then return end
  local npc = o and (tarefa or o.tipo == "batalha" or o.tipo == "bandidos" or (o.tipo == "cerco" and o.b == 2)) and o.a
  if npc and o.tipo == "batalha" then npc = CO.outro_lados(o) end                       -- v129
  if co_num(v) == 1 and CO.aliados() then
    log("batalha conjunta: recusado: somos do mesmo reino, so da para ajudar")           -- v129
    return
  end
  if not (npc and npc > 0) then
    pcall(game.display_message, TR("Essa batalha ja acabou.", "That battle is already over.", "Bu sava\197\159 zaten bitti."), 0xFFAA33)
    return
  end
  local apoio = (co_num(v) == 1) and "npc" or "jog"
  CO.espera, CO.esperaT, CO.esperaResp = "ajuda", getTime(), nil
  CO.conj = { npc = npc, apoio = apoio, ini = 1 - CO.meu_lado(),
              nomeN = tarefa and CO.tarefa_nome(o.tipo, npc) or
                      (o.tipo == "bandidos") and TR("Bandidos", "Bandits", "Haydutlar") or co_nome_party(npc) }
  local okPt, perto = true, ""
  if not tarefa then okPt, perto = pcall(CO.conj_perto, npc) end          -- v132
  if not okPt then log("batalha conjunta: erro ao procurar lordes: " .. tostring(perto)); perto = "" end
  CO.ev_enviar("ajuda", apoio .. ":" .. npc .. ":" .. perto)
  game.s12 = TR("Entrando na batalha de " .. co_nomeJ() .. " contra " .. CO.conj.nomeN .. "...", "Joining " .. co_nomeJ() .. "'s battle against " .. CO.conj.nomeN .. "...",
      co_nomeJ() .. " ile " .. CO.conj.nomeN .. " aras\196\177ndaki sava\197\159a kat\196\177l\196\177n\196\177yor...")
  game.reg0 = 1
  log("batalha conjunta: pedi para entrar ao lado de " .. (apoio == "npc" and CO.conj.nomeN or co_nomeJ()) ..
      ((perto ~= "") and ("; lordes perto: " .. perto) or ""))
end

-- H: chegou "ajuda_r". Devolve true se vai para a batalha
function CO.conj_resposta(dados)
  -- v135: tarefa em dupla: no fim, onde ele esta na cena ("/x/y/z/giro"): eu entro ao lado dele
  local antes, px, py, pz, pg = tostring(dados or ""):match("^(ok;.*);@(%-?[%d%.]+)/(%-?[%d%.]+)/(%-?[%d%.]+)/(%-?[%d%.]+)$")
  if antes then
    dados = antes
    if CO.conj then CO.conj.pos = { x = tonumber(px), y = tonumber(py), z = tonumber(pz), g = tonumber(pg) } end
  end
  -- v85: ok;tamanho;modo;tipo;cena;tropas do lado NPC;tropas de quem comecou
  local tam, modo, tipo, cena, ntp, ftp = tostring(dados or ""):match("^ok;(%d+);(%a+);(%a+);([^;]*);([^;]*);(.*)$")
  local cid = cena and tonumber(cena:match("^#(%d+)$") or "")
  if cid then cena = CO.cena_nome(cid) or cena end         -- v86: o outro PC mandou so o numero da cena
  if not (tam and CO.conj) then
    pcall(game.display_message, TR("Nao foi possivel entrar na batalha de " .. co_nomeJ() .. " (ela ja tinha acabado).", "Could not join " .. co_nomeJ() .. "'s battle (it was already over).",
      co_nomeJ() .. " oyuncusunun sava\197\159\196\177na kat\196\177l\196\177namad\196\177 (sava\197\159 zaten bitmi\197\159ti)."), 0xFFAA33)
    CO.conj = nil
    return false
  end
  -- v129: no fim: grupo inimigo de verdade; 1 = ele DEFENDE as muralhas; tropas e grupos aliados dele; grupos inimigos
  local ftp2, sn, sd, atp, agr, ngr = ftp:match("^([%d%.,]*);(%d+);([01]);([%d%.,]*);([%d,]*);([%d,]*)$")
  if ftp2 then
    ftp = ftp2
    CO.conj.def, CO.conj.atp, CO.conj.agr, CO.conj.ngr = sd == "1", atp, agr, ngr
    if tonumber(sn) ~= CO.conj.npc then
      CO.conj.npc = tonumber(sn)
      if tipo ~= "bandidos" then CO.conj.nomeN = co_nome_party(CO.conj.npc) end
    end
  end
  CO.conj.ntp, CO.conj.ftp, CO.conj.modo, CO.conj.tipo, CO.conj.cena = ntp, ftp, modo, tipo, cena
  CO.batalhaTam = tonumber(tam) or 150
  -- o grupo NPC aqui fica com as tropas que sobraram na batalha de la (a replica nao copia tropas). So num grupo do
  -- mapa sem outros anexados: guarnicao + lordes de um castelo, ou bandidos de vila, ficam como estao aqui
  local okA, viva = pcall(game.party_is_active, CO.conj.npc)
  if tipo == "grupo" and okA and viva == true and #CO.conj_grupos(CO.conj.npc) == 1 and
     not tostring(CO.conj.ngr or ""):find(",", 1, true) then       -- v132: ntp com lordes juntos nao e so deste grupo
    pcall(CO.pilhas_aplicar, CO.conj.npc, ntp)
  end
  pcall(game.display_message, TR("Entrando na batalha contra ", "Joining the battle against ", "Sava\197\159a kat\196\177l\196\177n\196\177yor, rakip: ") .. tostring(CO.conj.nomeN) .. "!", 0xFFAA33)
  log("batalha conjunta: " .. co_nomeJ() .. " aceitou; tamanho " .. CO.batalhaTam .. ", tropas de " ..
      tostring(CO.conj.nomeN) .. ": " .. tostring(ntp))
  CO.batalha_preparar("conj")
  return true
end

-- v129 (F, na luta): inimigo e aliado da MINHA batalha. Com dois grupos (entrei numa batalha ou defendo um cerco), o
-- jogo base sabe qual e qual ($g_enemy_party / $g_ally_party)
function CO.minha_batalha()
  local a, b = tostring(CO.meuEstado or ""):match("^batalha:(%-?%d+):(%-?%d+)")
  a, b = tonumber(a or ""), tonumber(b or "")
  if not (a and b and a > 0 and b > 0) then return nil end
  local sc = CO.script("script_coop_ler_inimigo")
  if sc and pcall(game.call_script, sc) then
    local e = co_num(game.reg0)
    if e == a then return a, b elseif e == b then return b, a end
  end
  return a, b
end

-- F: a cada 1 s da batalha do jogo base. m = estagio (CO.MISSAO_MODO). reg0 = 1: terminar a batalha agora
function coop_missao_tick(m)
  game.reg0 = 0
  local acabando = (co_num(m) or 0) < 0                     -- v135: a tarefa ja esta no fim: ninguem mais entra
  CO.missaoAtual = math.abs(co_num(m) or 0)
  if CO.TAREFA_M[CO.missaoAtual] then CO.tarefaM = CO.missaoAtual end
  if CO.conjSair then game.reg0 = 1; return end
  if CO.preso or not CO.con_ver() then return end          -- v130
  local inimB, aliaB = CO.minha_batalha()                  -- v129
  if inimB then
    local est = CO.meuEstado:match("^batalha:%-?%d+:%-?%d+") .. ":" .. inimB
    if est ~= CO.meuEstado then CO.meuEstado = est; CO.estado_enviar(); log("na luta: o meu inimigo e " .. co_nome_party(inimB)) end
  end
  game.reg0 = 0
  local tipo, dados = CO.ev_ler(ler("coop_in.txt"), function(tp) return tp == "ajuda" end)
  if tipo ~= "ajuda" then return end
  local apoio, npc, perto = tostring(dados or ""):match("^(%a+):(%d+):?(.*)$")
  npc = tonumber(npc)
  -- v85: batalha:N (campo ou vila defendida), cerco:X:2 (muralhas ou saque de vila), bandidos:V
  local tipoE = CO.meuEstado and CO.meuEstado:match("^(%a+):")
  local minha = CO.meuEstado and tonumber(CO.meuEstado:match("^%a+:(%d+)") or "")
  local tarefa = tipoE and CO.TAREFA[tipoE]                                               -- v135
  if not (tarefa or tipoE == "batalha" or tipoE == "bandidos" or (tipoE == "cerco" and CO.meuEstado:match(":2$"))) then minha = nil end
  if tarefa and (acabando or apoio ~= "jog" or tarefa[1] ~= CO.missaoAtual) then minha = nil end
  if inimB and (npc == inimB or npc == aliaB) then npc, minha = inimB, inimB end          -- v129: o inimigo de verdade
  if apoio == "npc" and CO.aliados() then minha = nil end                                 -- v129: aliado so ajuda
  if not (npc and minha == npc) then
    CO.ev_enviar("ajuda_r", "nao")
    log("batalha conjunta: pedido para a batalha com " .. tostring(npc) .. ", mas estou em " .. tostring(CO.meuEstado))
    return
  end
  CO.conj = { npc = npc, apoio = apoio, ini = CO.meu_lado(), nomeN = co_nome_party(npc), estado = tipoE,
              alia = (npc == inimB) and aliaB or nil, perto = perto }   -- v129; v132: perto
  local okC, cena = pcall(game.store_current_scene, 0)    -- v85: cerco e vila continuam na MESMA cena
  CO.conj.cenaId = okC and co_num(cena) or nil
  if tipoE == "bandidos" then CO.conj.nomeN = TR("Bandidos", "Bandits", "Haydutlar") end
  if tarefa then                                                                          -- v135: continua de onde estou
    CO.conj.nomeN, CO.conj.npos = CO.tarefa_nome(tipoE, npc), {}
    local okA, eu = pcall(game.get_player_agent_no, 0)
    CO.conj.pos = CO.tarefa_pos(okA and co_num(eu) or -1)
  end
  CO.conjSair = true
  local txt = TR(co_nomeJ() .. (apoio == "npc" and (" entrou na batalha ao lado de " .. CO.conj.nomeN .. "!") or
              " veio ajudar voce!") .. " A batalha continua no servidor...",
              co_nomeJ() .. (apoio == "npc" and (" joined the battle on the side of " .. CO.conj.nomeN .. "!") or
              " came to help you!") .. " The battle continues on the server...",
      co_nomeJ() .. (apoio == "npc" and (" sava\197\159a " .. CO.conj.nomeN .. " taraf\196\177nda kat\196\177ld\196\177!") or
              " size yard\196\177ma geldi!") .. " Sava\197\159 sunucuda devam ediyor...")
  pcall(game.display_message, txt, 0xFFAA33)
  log("batalha conjunta: " .. txt)
  game.reg0 = 1
end

-- v86: nome da cena pelo id, pela ORDEM das cenas no scenes.txt do proprio modulo (existe nos dois PCs; no teste das
-- 23:28 o PC2 nao achou o nome e o cerco de Suno foi para a cena aleatoria). msfiles/ID_scenes.py fica de reserva.
function CO.cena_nome(id)
  id = co_num(id)
  if not id then return nil end
  if not CO.cenas then
    CO.cenas = {}
    for _, cam in ipairs({ "../scenes.txt", "..\\scenes.txt", "Modules/warband_coop/scenes.txt" }) do
      local txt = ler(cam)
      if txt then
        for n in txt:gmatch("scn_([%w_]+)") do CO.cenas[#CO.cenas + 1] = n end
        break
      end
    end
    log("cenas lidas do scenes.txt: " .. #CO.cenas)
  end
  if CO.cenas[id + 1] then return CO.cenas[id + 1] end
  CO.id("ID_scenes.py", "scn_random_scene")
  for n, v in pairs(CO.ids["ID_scenes.py"] or {}) do
    if v == id and n:match("^scn_") then return n:sub(5) end
  end
  log("cena " .. id .. ": nome nao encontrado")
  return nil
end

-- v86: estagio pela missao do jogo base (coop_conj_sair no module_mission_templates): 1 campo, 2 muralhas (escada ou
-- torre), 3 saida dos defensores, 4 sala do lorde (castelo), 5 centro da cidade, 6 vila
CO.MISSAO_MODO = { [1] = "campo", [2] = "cerco", [3] = "saida", [4] = "sala", [5] = "praca", [6] = "vila",
                   [7] = "covil", [8] = "emboscada", [9] = "fuga" }      -- v135

-- v85: tropas (so as que podem lutar) de um grupo e dos grupos anexados a ele: a guarnicao e os lordes dentro de um
-- castelo/cidade, ou o exercito de um lorde. Lordes (herois) vao junto.
function CO.conj_grupos(id)
  local L = { id }
  local okN, n = pcall(game.party_get_num_attached_parties, 0, id)
  for i = 0, ((okN and co_num(n)) or 0) - 1 do
    local okA, a = pcall(game.party_get_attached_party_with_rank, 0, id, i)
    if okA and co_num(a) and co_num(a) >= 0 then L[#L + 1] = co_num(a) end
  end
  return L
end

function CO.conj_tropas_lado(id)
  local T = {}
  for _, g in ipairs(CO.conj_grupos(id)) do
    local s = CO.pilhas(g, true)
    if s and s ~= "" then T[#T + 1] = s end
  end
  return table.concat(T, ",")
end

-- v85: inimigos vivos contados na batalha daqui (coop_missao_inimigo; -1 zera)
-- v135: ag = o agente (so nas tarefas): na conjunta ele nasce onde estava
function coop_missao_inimigo(tr, ag)
  tr = co_num(tr)
  if not tr or tr < 0 then CO.conjVivos = {}; return end
  CO.conjVivos = CO.conjVivos or {}
  CO.conjVivos[tr] = (CO.conjVivos[tr] or 0) + 1
  local C = CO.conj
  local p = ag and C and C.npos and CO.tarefa_pos(co_num(ag))
  if p then
    C.npos[tr] = C.npos[tr] or {}
    table.insert(C.npos[tr], p)
  end
end

-- v135: lordes que eu tirei da prisao e lutam comigo (slot_troop_mission_participation = 2) ou esperam (3)
function CO.fuga_lordes(so)
  local F, L = CO.faixas(), {}
  for tr = F.heroiIni, F.heroiFim do
    local ok, v = pcall(game.troop_get_slot, 0, tr, 149)
    v = ok and co_num(v) or 0
    if v == so or (not so and v >= 1) then L[#L + 1] = tr end
  end
  return L
end

function CO.conj_vivos_texto()
  local L = {}
  for tr, n in pairs(CO.conjVivos or {}) do L[#L + 1] = tr .. "." .. n end
  return table.concat(L, ",")
end

-- F: tela do fim da batalha (battle_debrief). reg0 = 1: ir para a batalha conjunta
function coop_conj_pos_missao()
  game.reg0 = 0
  if not CO.conjSair then return end
  CO.conjSair = nil
  local C = CO.conj
  if not C then return end
  -- ele cancelou a espera enquanto eu saia? entao a minha batalha continua como no jogo base
  local tipo = CO.ev_ler(ler("coop_in.txt"), function(tp) return tp == "cancelar" end)
  local okA, viva = pcall(game.party_is_active, C.npc)
  if tipo == "cancelar" or not (okA and viva == true) then
    CO.conj = nil
    CO.ev_enviar("ajuda_r", "nao")
    pcall(game.display_message, co_nomeJ() .. TR(" desistiu de entrar na batalha.", " gave up joining the battle.", " sava\197\159a kat\196\177lmaktan vazge\195\167ti."), 0xFFAA33)
    return
  end
  local mp = game.const.p_main_party
  local okS, s = pcall(game.options_get_battle_size, 0)
  local tam = math.floor(30 + ((okS and co_num(s)) or 1000) * 120 / 1000)
  -- v86: o estagio vem da missao do jogo base (cada etapa do cerco tem a sua) e a cena e SEMPRE a mesma da batalha
  -- daqui (muralhas, sala do lorde, centro da cidade, vila); so o campo usa a cena multiplayer pelo terreno. Se o nome
  -- da cena nao for achado aqui, vai o numero ("#id") e o host procura.
  local nomeCena = CO.cena_nome(C.cenaId)
  C.modo = CO.MISSAO_MODO[CO.missaoAtual or 0]
  if not C.modo then
    C.modo = (nomeCena or ""):match("^village") and "vila" or ((C.estado == "cerco") and "cerco" or "campo")
  end
  if C.modo == "campo" then
    C.cena = CO.pvp_cena()
  else
    C.cena = nomeCena or (C.cenaId and ("#" .. C.cenaId)) or CO.pvp_cena()
  end
  if C.estado == "bandidos" then
    C.tipo, C.ntp = "bandidos", CO.conj_vivos_texto()      -- os bandidos vivos na batalha daqui
  elseif CO.TAREFA[C.estado] then                          -- v135: os vivos primeiro, depois os que ainda iam chegar
    C.tipo, C.ntp = C.estado, CO.conj_vivos_texto()
    if C.faltam and C.faltam ~= "" then C.ntp = C.ntp .. ((C.ntp ~= "") and "," or "") .. C.faltam end
  else
    -- v129: "centro" tambem quando ajudo um lorde aliado a atacar uma cidade (batalha:cidade:lorde)
    C.tipo, C.ntp = (C.estado == "cerco" or CO.eh_centro(C.npc)) and "centro" or "grupo", CO.conj_tropas_lado(C.npc)
  end
  C.ftp = CO.pilhas(mp, true)
  -- v129: defendo as muralhas? (o inimigo e o exercito que sitia, nao o lugar)
  C.def = (PVP.CERCO[C.modo] and C.alia and CO.eh_centro(C.alia) and not CO.eh_centro(C.npc)) and true or nil
  do
    -- v129: quem luta ao meu lado na batalha do jogo base (guarnicao, lordes aliados) continua na conjunta
    -- v132: no encontro comum o jogo base anexa os lordes amigos ao MEU grupo ($g_ally_party = -1): so olhar C.alia fazia
    -- o exercito deles sumir. E entram os lordes que chegaram perto no mapa do outro jogador (C.perto)
    local T, G, usados = {}, {}, { [mp] = true, [C.npc] = true }
    if ghost then usados[ghost] = true end
    local tarefa = CO.TAREFA[C.estado]
    local gn = (tarefa or C.estado == "bandidos") and {} or CO.conj_grupos(C.npc)
    for _, g in ipairs(gn) do usados[g] = true end
    local function aliado(g)
      local tp = CO.pilhas(g, true)
      if tp ~= "" then T[#T + 1] = tp; G[#G + 1] = g end
    end
    if C.estado == "fuga" then                             -- v135: o lorde resgatado continua lutando ao meu lado
      for _, l in ipairs(CO.fuga_lordes(2)) do T[#T + 1] = l .. ".1" end
    end
    for _, dono in ipairs(tarefa and {} or { C.alia or mp, mp }) do
      for _, g in ipairs(CO.conj_grupos(dono)) do
        if not usados[g] then usados[g] = true; aliado(g) end
      end
    end
    local okL, A, N = pcall(CO.conj_lordes, C, usados)
    if okL then
      for _, g in ipairs(A) do aliado(g) end
      for _, g in ipairs(N) do
        gn[#gn + 1] = g
        local tp = CO.pilhas(g, true)
        C.ntp = (C.ntp ~= "") and (C.ntp .. "," .. tp) or tp
        pcall(game.party_set_ai_behavior, g, game.const.ai_bhvr_hold or 0)
      end
    else log("batalha conjunta: erro nos lordes que chegavam: " .. tostring(A)) end
    C.atp, C.agr = table.concat(T, ","), table.concat(G, ",")
    C.ngr = table.concat(gn, ",")
  end
  CO.batalhaTam = math.max(30, math.min(150, tam))
  CO.ev_enviar("ajuda_r", "ok;" .. CO.batalhaTam .. ";" .. C.modo .. ";" .. C.tipo .. ";" .. C.cena .. ";" .. C.ntp .. ";" .. C.ftp ..
               ";" .. C.npc .. ";" .. (C.def and 1 or 0) .. ";" .. C.atp .. ";" .. C.agr .. ";" .. C.ngr ..       -- v129
               ((C.pos and CO.TAREFA[C.estado]) and string.format(";@%.2f/%.2f/%.2f/%.1f", C.pos.x, C.pos.y, C.pos.z, C.pos.g) or ""))
  -- o grupo NPC fica parado e ninguem me ataca ate eu sair do mundo
  if C.tipo == "grupo" then pcall(game.party_set_ai_behavior, C.npc, game.const.ai_bhvr_hold or 0) end
  local sc = CO.script("script_set_parties_around_player_ignore_player")
  if sc then pcall(game.call_script, sc, 8, 1) end
  log("batalha conjunta: sai da batalha contra " .. tostring(C.nomeN) .. " (tamanho " .. CO.batalhaTam ..
      "; tropas dele " .. C.ntp .. "; minhas " .. C.ftp .. (C.def and "; eu DEFENDO as muralhas" or "") ..
      ((C.atp ~= "") and ("; aliados " .. C.atp .. " (grupos " .. C.agr .. ")") or "") .. ")")
  CO.batalha_preparar("conj")
  -- v130: o jogo base mandou simular a batalha do mapa assim que eu saisse do encontro: Praven (4 contra 242) caia antes
  -- da conjunta abrir. Com a marca a do mapa fica parada; solta em CO.pvp_tick, depois do resultado
  CO.conjTrava = true
  pcall(CO.esp_marca, 1)
  game.reg0 = 1
end

-- menu coop_tamanho (quem foi atacado): 150, 120, 95, 75, 50 ou 30
function coop_tamanho_escolher(n)
  CO.batalhaTam = math.max(30, math.min(150, tonumber(n) or 150))
  game.s10 = co_nomeJ()
  log("batalha: tamanho escolhido por quem foi atacado: " .. CO.batalhaTam)
end

-- reg0 = 1: fechar a espera; reg1 = 1: sair do encontro
function coop_espera_tick()
  game.reg0, game.reg1 = 0, 0
  if not CO.espera then game.reg0 = 1; return end
  if CO.espera == "vilaS" then CO.vila_espera_saqueador(); return end   -- v119: esperando o exercito dele grudar
  if CO.espera == "tn" then                           -- v120: esperando o dono do torneio me aceitar
    local okT, errT = pcall(CO.tn_espera_tick)
    if not okT then log("torneio: erro na espera: " .. tostring(errT)); CO.tn, CO.espera, game.reg0 = nil, nil, 1 end
    return
  end
  local tipo, dados
  if CO.esperaResp then                               -- v75: resposta que chegou antes desta tela abrir
    tipo, dados = CO.esperaResp.tipo, CO.esperaResp.dados
    CO.esperaResp = nil
  else
    local t = ler("coop_in.txt")
    tipo, dados = CO.ev_ler(t, function(tp) return tp == "duelo_r" or tp == "ataque_r" or tp == "ajuda_r" or tp == "vila_div" or tp == "vas_r" end)
  end
  local nome = co_nomeJ()
  if tipo == "vila_div" then
    -- v116: quem saqueia decidiu (eu esperava): 1 = saqueamos juntos (reg1 = 3 abre o menu que comeca o meu saque)
    local V = CO.vilaDiv
    if CO.espera == "vila" and V then
      game.reg1 = CO.vila_resposta(dados) and 3 or 4
      CO.espera, game.reg0 = nil, 1
    end
  elseif tipo == "vas_r" then                            -- v122: resposta ao convite/pedido (vassalo, marechal)
    CO.vas_resposta(dados)
    CO.espera, game.reg0, game.reg1 = nil, 1, 1
  elseif tipo == "ajuda_r" then
    -- v83: resposta ao pedido de entrar na batalha dele (reg1 = 2 abre o "Carregando batalha...")
    if CO.espera == "ajuda" and CO.conj_resposta(dados) then game.reg1 = 2 end
    CO.espera, game.reg0 = nil, 1
  elseif tipo == "duelo_r" then
    if dados == "1" then
      -- v74: ele aceitou: os dois vao para o duelo (reg1 = 2 abre o "Carregando batalha...")
      pcall(game.display_message, nome .. TR(" aceitou o duelo! Preparando a arena...", " accepted the duel! Preparing the arena...", " d\195\188elloyu kabul etti! Arena haz\196\177rlan\196\177yor..."), 0xFFAA33)
      CO.batalha_preparar("duelo")
      game.reg1 = 2
    else
      pcall(game.display_message, nome .. TR(" recusou o duelo.", " refused the duel.", " d\195\188elloyu reddetti."), 0xFFAA33)
    end
    CO.espera, game.reg0 = nil, 1
  elseif tipo == "ataque_r" then
    local n = tonumber((dados or ""):match("^fugiu:(%d+)$") or "")
    if n then
      pcall(game.display_message, TR(nome .. " fugiu e perdeu " .. n .. " soldado(s) na fuga.", nome .. " fled and lost " .. n .. " soldier(s) while fleeing.",
      nome .. " ka\195\167t\196\177 ve ka\195\167arken " .. n .. " asker kaybetti."), 0xFFAA33)
      game.reg1 = 1
    else
      local tam = tonumber((dados or ""):match("^lutar:(%d+)$") or "")   -- v81: tamanho que ele escolheu
      CO.batalhaTam = tam or 150
      log("batalha: tamanho escolhido por " .. nome .. ": " .. CO.batalhaTam)
      -- v65: ele aceitou a batalha: reg1 = 2 abre direto o "Carregando batalha..." (salva e sai sozinho)
      pcall(game.display_message, nome .. TR(" escolheu lutar! Preparando a batalha...", " chose to fight! Preparing the battle...", " sava\197\159may\196\177 se\195\167ti! Sava\197\159 haz\196\177rlan\196\177yor..."), 0xFFAA33)
      CO.batalha_preparar()
      game.reg1 = 2
    end
    CO.espera, game.reg0 = nil, 1
  elseif getTime() - CO.esperaT > ((CO.espera == "vila") and 180000 or 90000) then
    pcall(game.display_message, nome .. TR(" nao respondeu.", " did not answer.", " cevap vermedi."), 0xFFAA33)
    if CO.espera == "vila" then
      if CO.vilaDiv then CO.ev_enviar("vila_sair", CO.vilaDiv.v) end
      CO.vilaDiv, game.reg1 = nil, 4
    else
      CO.ev_enviar("cancelar", CO.espera)              -- v81: a tela dele fecha (nao pode mais aceitar)
      if CO.espera == "vas" then CO.vas.pedi = nil end -- v122
    end
    if CO.espera == "ajuda" then CO.conj = nil end
    CO.espera, game.reg0 = nil, 1
  end
end

-- ---------------------------------------------------------------------------------
-- v116: SAQUE DE VILA EM DUPLA. Depois da vitoria conjunta contra os aldeoes de uma vila que um jogador comecou a
-- saquear: quem comecou (saqueador) escolhe se divide o saque com quem ajudou (menu coop_vila_dividir); quem ajudou
-- (ajudante) escolhe esperar essa decisao ou ir embora (menu coop_vila_esperar + tela de espera). Dividido: cada um
-- saqueia a vila no proprio jogo (5 h, como o saque normal) e no fim cada um leva METADE do ouro e dos itens
-- (village_loot_complete pergunta coop_vila_parte). Se um dos dois sai antes do fim, o outro fica com tudo.
-- Eventos: "vila_div" = "1:vila" ou "0:vila" (saqueador -> ajudante); "vila_sair" = "vila" (quem desistiu).
-- ---------------------------------------------------------------------------------
function CO.eh_vila(v)
  local c = game.const
  v = co_num(v)
  return v and c.p_village_1 and c.p_salt_mine and v >= c.p_village_1 and v < c.p_salt_mine
end

-- os dois jogadores estao em paz (sem reino, mesmo reino, ou reinos sem guerra)? (mesma regra de doar tropas)
function CO.jogadores_em_paz()
  local okP = pcall(coop_pode_doar)
  return okP and game.reg0 == 1
end

-- v119: FLUXO NOVO (pedido do teste de 15/12). Depois da vitoria conjunta contra os aldeoes (ou o lorde que veio
-- defender a vila):
--  1. os dois veem a tela de saque da batalha;
--  2. AJUDANTE: sem tela de escolha. Ao fechar a tela de saque, o exercito dele GRUDA no saqueador (fica junto do
--     fantasma dele no mapa) e avisa ("vila_grudei", repetido a cada 3 s ate a resposta);
--  3. SAQUEADOR: ao fechar a tela de saque, o jogo fica PAUSADO (tela de espera) ate o ajudante grudar; grudou -> a
--     decisao (dividir ou nao). Sem grudar em 10 s: nao divide sozinho;
--  4. dividir: o ajudante saqueia junto (no proprio jogo) e continua grudado ate o fim; o fim do saqueador ("vila_fim")
--     fecha o do ajudante na mesma hora, para a tela de saque da vila aparecer para os dois. Nao dividir: livre;
--  5. grudados (antes do fim): lorde atacou um dos dois -> o outro entra sozinho na batalha, ao lado dele (CO.grude_tick);
--  6. depois de QUALQUER batalha durante o saque, o saque volta sozinho em 2 s (CO.vilaRetomar); clicar no mapa durante
--     o saque abre a caixa "continuar ou parar" (CO.saque_cancelar_tick).
-- Eventos: "vila_grudei" = vila (ajudante -> saqueador); "vila_div" = "1:vila"/"0:vila"; "vila_fim" = vila (saqueador
-- terminou); "vila_sair" = vila (quem desistiu).
CO.VILA_ESPERA_GRUDE = 10000      -- saqueador espera o ajudante grudar (depois: nao divide)
CO.VILA_RETOMAR = 2000            -- o saque volta sozinho 2 s depois da batalha
CO.VILA_RAIO_GRUDE = 0.4          -- distancia maxima do exercito grudado ao fantasma de quem saqueia
CO.VILA_PROG_ESPERA = 79          -- progresso do saque do ajudante fica aqui ate o fim do saqueador (79 + 21 = 100)

function CO.vila_nome(v)
  game.str_store_party_name(5, v)
  return tostring(game.s5)
end

-- (ajudante) resposta do saqueador. true = saqueamos juntos (o meu saque comeca no mapa)
function CO.vila_resposta(dados)
  local V = CO.vilaDiv
  local d, v = tostring(dados or ""):match("^(%d):(%d+)$")
  if not (V and V.papel == "ajudante" and tonumber(v) == V.v) then return false end
  if V.fase == "saqueando" then return V.dividido == true end   -- resposta repetida
  local nome, vila = co_nomeJ(), CO.vila_nome(V.v)
  if d == "1" then
    V.dividido, V.fase = true, "saqueando"
    CO.vilaRetomar = { v = V.v, t = getTime(), novo = true }
    pcall(game.display_message, TR(nome .. " vai dividir o saque de " .. vila .. " com voce! Seu exercito fica junto do dele ate o fim do saque.",
      nome .. " will share the loot of " .. vila .. " with you! Your army stays with his until the looting is over.",
      nome .. ", " .. vila .. " ya\196\159mas\196\177n\196\177 sizinle payla\197\159acak! Ordunuz ya\196\159ma bitene kadar onunla kal\196\177r."), 0x33FF33)
    log("saque em dupla: " .. nome .. " aceitou dividir o saque de " .. vila)
    return true
  end
  pcall(game.display_message, TR(nome .. " decidiu saquear " .. vila .. " sozinho. Voce esta livre.", nome .. " decided to loot " .. vila .. " alone. You are free.",
    nome .. ", " .. vila .. " k\195\182y\195\188n\195\188 tek ba\197\159\196\177na ya\196\159malamaya karar verdi. Serbestsiniz."), 0xFFAA33)
  log("saque em dupla: " .. nome .. " vai saquear " .. vila .. " sozinho; meu exercito foi solto")
  CO.vilaDiv = nil
  return false
end

-- v119: a vila que estava sendo saqueada quando a batalha conjunta contra um grupo (lorde que veio defender) comecou.
-- eu = true: eu comecei a batalha (o meu saque: CO.saqueAntes); false: o saque do outro jogador (|vr| dele, ou a vila
-- perto de mim sendo saqueada por outro que nao eu). nil = ninguem saqueava
function CO.vila_do_saque(eu)
  local c = game.const
  if eu then
    local v = CO.saqueAntes and CO.saqueAntes.v
    if not v then local ok, s = pcall(CO.saque_meu); v = ok and s or nil end
    return CO.eh_vila(v) and v or nil
  end
  local O = CO.vilaOutro
  if O and O.st == 1 and CO.eh_vila(O.v) then return O.v end
  if not (c.p_village_1 and c.p_salt_mine) then return nil end
  local melhor, dm = nil, 4
  for v = c.p_village_1, c.p_salt_mine - 1 do
    local st, _, _, _, por = CO.vila_ler(v)
    if st == 1 and por ~= c.p_main_party then
      local okD, d = pcall(game.store_distance_to_party_from_party, 0, v, c.p_main_party)
      d = okD and tonumber(d) or 99
      if d < dm then melhor, dm = v, d end
    end
  end
  return melhor
end

-- grudado = meu exercito fica junto do fantasma de quem saqueia
function CO.vila_grudado(V)
  V = V or CO.vilaDiv
  if not V or V.saiu then return false end
  if V.papel == "ajudante" then return V.fase == "grudado" or (V.fase == "saqueando" and V.dividido == true) end
  return V.grudou == true and (V.fase ~= "saqueando" or V.dividido == true)
end

-- livre para abrir uma tela daqui (mapa, sem nada aberto)
function CO.vila_livre()
  return not (CO.saque or CO.batalha or CO.meuEstado or CO.atacado or CO.espera or CO.convitePend)
end

-- no mapa livre: o saque que volta, o grude do ajudante, a espera/decisao do saqueador
function CO.vila_div_tick(agora)
  local Rt = CO.vilaRetomar                              -- v116b: venci a batalha: o saque continua
  if Rt and CO.vila_livre() and agora - Rt.t >= CO.VILA_RETOMAR and agora - (Rt.tent or -1e9) > 3000 then
    local st, _, _, _, por = CO.vila_ler(Rt.v)
    local m = CO.menu("menu_coop_vila_saquear")
    local meu = (st == 1 and por == game.const.p_main_party)
    -- v116c: novo = saque que ainda vai comecar. v119: ou o saque do outro jogador ja em andamento (ajudei contra o
    -- lorde que veio defender a vila): o meu comeca na mesma vila
    local valeu = meu or (Rt.novo and (st == 0 or (st == 1 and por ~= game.const.p_main_party)))
    if agora - Rt.t > 180000 or not m or not valeu then
      log("saque: nao deu para comecar/retomar o saque da vila " .. Rt.v .. " (estado " .. tostring(st) .. ")")
      CO.vilaRetomar = nil
    else
      Rt.tent = agora
      local vila = CO.vila_nome(Rt.v)
      pcall(game.display_message, TR("Voce continua saqueando " .. vila .. ".", "You keep looting " .. vila .. ".",
        vila .. " ya\196\159malamaya devam ediyorsunuz."), 0x66FF66)
      pcall(game.jump_to_menu, m)
    end
    return
  end
  local V = CO.vilaDiv
  if not V then return end
  local c = game.const
  if V.fase == "saqueando" then
    -- v116: o meu saque acabou sem terminar (fui atacado e perdi, sai do lugar, cancelei): o outro fica com tudo
    local st, _, _, _, por = CO.vila_ler(V.v)
    if V.comecouT and agora - V.comecouT > 5000 and not (st == 1 and por == c.p_main_party) and st ~= 2 and not CO.vilaRetomar then
      if V.dividido then CO.ev_enviar("vila_sair", V.v) end
      log("saque em dupla: o meu saque de " .. V.v .. " parou antes do fim")
      CO.vilaDiv = nil
      return
    end
    -- v119: o saque do ajudante espera o do saqueador terminar (as telas de saque da vila aparecem juntas)
    if V.papel == "ajudante" and V.dividido and not V.saiu and not V.fimOutro and st == 1 and por == c.p_main_party then
      local okP, prog = pcall(game.party_get_slot, 0, V.v, 36)     -- slot_village_raid_progress
      if okP and (co_num(prog) or 0) > CO.VILA_PROG_ESPERA then pcall(game.party_set_slot, V.v, 36, CO.VILA_PROG_ESPERA) end
    end
    return
  end
  if V.papel == "ajudante" then
    if V.fase == "decidir" then
      -- 1. primeiro a tela de saque da batalha; fechou -> grudo no saqueador
      if not CO.vila_livre() or agora - V.t < 1500 then return end
      V.fase, V.grudeT, V.envT = "grudado", agora, agora
      CO.ev_enviar("vila_grudei", V.v)
      local vila = CO.vila_nome(V.v)
      pcall(game.display_message, TR("Seu exercito fica junto de " .. co_nomeJ() .. ": ele decide se divide o saque de " .. vila .. " com voce.",
        "Your army stays with " .. co_nomeJ() .. ": he decides whether to share the loot of " .. vila .. " with you.",
        "Ordunuz " .. co_nomeJ() .. " ile kal\196\177yor: " .. vila .. " ya\196\159mas\196\177n\196\177 sizinle payla\197\159\196\177p payla\197\159mayaca\196\159\196\177na o karar verir."), 0xFFAA33)
      log("saque em dupla: grudei no " .. co_nomeJ() .. " (vila " .. V.v .. "); esperando a decisao")
    elseif V.fase == "grudado" then
      if agora - V.grudeT > 180000 then
        log("saque em dupla: sem decisao em 3 min; meu exercito foi solto")
        CO.ev_enviar("vila_sair", V.v)
        CO.vilaDiv = nil
      elseif agora - (V.envT or 0) >= 3000 then
        V.envT = agora
        CO.ev_enviar("vila_grudei", V.v)                 -- os eventos sao um so por vez: repete ate a resposta
      end
    end
    return
  end
  -- saqueador
  if V.fase ~= "decidir" or V.aberto then return end
  if not CO.vila_livre() or agora - V.t < 1500 or agora - (V.tent or -1e9) < 3000 then return end
  if agora - V.t > 180000 then
    log("saque em dupla: nao deu para abrir a decisao em 3 min")
    CO.vilaDiv = nil
    return
  end
  V.tent = agora
  game.s10, game.s11 = CO.vila_nome(V.v), co_nomeJ()
  CO.meuEstado, CO.meuEstadoT = "dialogo:-1", agora       -- ocupado: o outro nao me aborda agora
  pcall(CO.estado_enviar)
  if V.grudou or V.saiu then
    -- ele ja grudou (ou ja foi embora: a decisao vira "sozinho"): a decisao direto
    local m = CO.menu("menu_coop_vila_dividir")
    if not m then CO.vilaDiv = nil; return end
    V.aberto = true
    CO.atacado = { tipo = "vila" }                       -- v116c: a vigia fecha a tela se ele for embora
    log("saque em dupla: abrindo a decisao de dividir (" .. game.s10 .. ")")
    pcall(game.jump_to_menu, m)
    return
  end
  -- pausado esperando o exercito dele grudar no meu (10 s)
  local m = CO.menu("menu_coop_espera_abrir")
  if not m then CO.vilaDiv = nil; return end
  V.aberto, V.fase = true, "aguardando"
  CO.espera, CO.esperaT, CO.esperaResp = "vilaS", getTime(), nil
  game.s12 = TR("Esperando o exercito de " .. co_nomeJ() .. " se juntar ao seu...", "Waiting for " .. co_nomeJ() .. "'s army to join yours...",
    co_nomeJ() .. " ordusunun sizinkine kat\196\177lmas\196\177 bekleniyor...")
  log("saque em dupla: esperando o exercito de " .. co_nomeJ() .. " grudar no meu (" .. game.s10 .. ")")
  pcall(game.jump_to_menu, m)
end

-- (menu coop_espera_abrir) reg0 = 1 abrir a tela de espera; 0 = nao ha espera (volta ao mapa)
function coop_espera_aberta()
  game.reg0 = CO.espera and 1 or 0
end

-- (tela de espera, saqueador) o ajudante grudou? reg0 = 1 fechar; reg1 = 5 abrir a decisao, 4 voltar ao mapa
function CO.vila_espera_saqueador()
  local V = CO.vilaDiv
  if not (V and V.papel == "saqueador") then CO.espera, game.reg0, game.reg1 = nil, 1, 4; return end
  if not (V.grudou or V.saiu) then
    local tipo, dados = CO.ev_ler(ler("coop_in.txt"), function(tp) return tp == "vila_grudei" or tp == "vila_sair" end)
    if tonumber(dados) == V.v then
      if tipo == "vila_grudei" then V.grudou = true elseif tipo == "vila_sair" then V.saiu = true end
    end
  end
  if V.grudou and not V.saiu then
    game.s10, game.s11 = CO.vila_nome(V.v), co_nomeJ()
    V.fase = "decidir"
    CO.atacado = { tipo = "vila" }
    CO.espera, game.reg0, game.reg1 = nil, 1, 5
    log("saque em dupla: o exercito de " .. co_nomeJ() .. " grudou no meu; abrindo a decisao")
    return
  end
  if V.saiu or getTime() - CO.esperaT > CO.VILA_ESPERA_GRUDE then
    local vila = CO.vila_nome(V.v)
    pcall(game.display_message, TR(co_nomeJ() .. " nao juntou o exercito ao seu a tempo: voce saqueia " .. vila .. " sozinho.",
      co_nomeJ() .. " did not join your army in time: you loot " .. vila .. " alone.",
      co_nomeJ() .. " ordusunu zaman\196\177nda size katmad\196\177: " .. vila .. " k\195\182y\195\188n\195\188 tek ba\197\159\196\177n\196\177za ya\196\159mal\196\177yorsunuz."), 0xFFAA33)
    log("saque em dupla: " .. co_nomeJ() .. " nao grudou em " .. (CO.VILA_ESPERA_GRUDE / 1000) .. " s; saqueio sozinho")
    V.fase = "decidir"
    coop_vila_decidir(0)
    CO.espera, game.reg0, game.reg1 = nil, 1, 4
  end
end

-- (menu coop_vila_dividir, saqueador) d = 1 dividir, 0 sozinho. reg0 = vila (o menu comeca o saque) ou -1
function coop_vila_decidir(d)
  game.reg0 = -1
  local V = CO.vilaDiv
  if not (V and V.papel == "saqueador") then return end
  d = co_num(d) or 0
  if d == 1 and V.saiu then
    pcall(game.display_message, TR(co_nomeJ() .. " ja foi embora: voce saqueia sozinho.", co_nomeJ() .. " already left: you loot alone.",
      co_nomeJ() .. " zaten gitti: tek ba\197\159\196\177n\196\177za ya\196\159mal\196\177yorsunuz."), 0xFFAA33)
    d = 0
  end
  -- v116c: o saque comeca no mapa (CO.vilaRetomar novo); comecouT so ao comecar
  V.dividido, V.fase, V.decisao = (d == 1), "saqueando", d
  if not V.saiu then CO.ev_enviar("vila_div", d .. ":" .. V.v) end
  CO.vilaRetomar = { v = V.v, t = getTime() - CO.VILA_RETOMAR + 500, novo = true }
  if CO.atacado and CO.atacado.tipo == "vila" then CO.atacado = nil end
  if d ~= 1 then CO.vilaDiv = nil end
  game.reg0 = V.v
  log("saque em dupla: " .. ((d == 1) and "dividir" or "saquear sozinho") .. " (vila " .. V.v .. ")")
end

-- (menu antigo coop_vila_esperar; o ajudante nao escolhe mais nada na v119) reg0 = 0: mapa
function coop_vila_esperar(w)
  game.reg0 = 0
end

-- (menu coop_vila_saquear) reg0 = vila ou -1
function coop_vila_minha()
  local Rt = CO.vilaRetomar                              -- v116b: retomar o meu saque depois da batalha
  if Rt then
    CO.vilaRetomar, game.reg0 = nil, Rt.v
    if CO.vilaDiv and CO.vilaDiv.v == Rt.v then CO.vilaDiv.comecouT = getTime() end
    CO.saqueIniT = getTime()
    log("saque: " .. (Rt.novo and "comecei" or "retomei") .. " o saque da vila " .. Rt.v)
    return
  end
  local V = CO.vilaDiv
  game.reg0 = (V and V.dividido) and V.v or -1
  if V and V.dividido then V.comecouT = getTime(); CO.saqueIniT = getTime() end
end

-- (village_loot_complete) reg0 = 2 se o saque desta vila e dividido (metade do ouro e dos itens), senao 1
function coop_vila_parte(v)
  game.reg0 = 1
  local V = CO.vilaDiv
  if V and V.dividido and not V.saiu and V.v == co_num(v) then game.reg0 = 2 end
end

-- (village_loot_complete, depois de dar o saque) fim do saque em dupla desta vila
function coop_vila_fim(v)
  local V = CO.vilaDiv
  if V and V.v == co_num(v) then
    if V.papel == "saqueador" and V.dividido and not V.saiu then CO.ev_enviar("vila_fim", V.v) end   -- v119
    log("saque em dupla: fim do saque de " .. V.v .. (V.dividido and not V.saiu and " (dividido)" or ""))
    CO.vilaDiv = nil
  end
end

-- v119: eventos do saque em dupla que chegam no mapa (CO.ev_mapa)
function CO.vila_evento(tipo, dados)
  local V = CO.vilaDiv
  local v = tonumber(tostring(dados or ""):match("(%d+)$") or "")
  if tipo == "vila_grudei" then
    if V and V.papel == "saqueador" and V.v == v and V.decisao == nil then
      if not V.grudou then log("saque em dupla: o exercito de " .. co_nomeJ() .. " grudou no meu") end
      V.grudou = true
    elseif v then
      -- ja decidi (ou nao ha mais saque em dupla): repete a resposta (ele so repete o aviso enquanto nao a recebe)
      local d = (V and V.v == v and V.decisao == 1) and 1 or 0
      CO.ev_enviar("vila_div", d .. ":" .. v)
    end
  elseif tipo == "vila_div" then
    if V and V.papel == "ajudante" then CO.vila_resposta(dados) end
  elseif tipo == "vila_fim" then
    if V and V.papel == "ajudante" and V.v == v and V.dividido then
      V.fimOutro = true
      pcall(game.party_set_slot, V.v, 36, 100)            -- o meu saque fecha na proxima hora do descanso
      log("saque em dupla: " .. co_nomeJ() .. " terminou o saque de " .. V.v .. "; o meu fecha agora")
    end
  end
end

-- v119: o exercito de quem ajudou fica junto do fantasma de quem saqueia; e, grudados, um lorde que atacar um dos dois
-- puxa o outro para a batalha (sem perguntar)
function CO.grude_tick(agora)
  local V = CO.vilaDiv
  if not (V and CO.vila_grudado(V)) then return end
  pcall(CO.grude_invisivel, V, agora)                   -- v119c: o exercito grudado nao e visto pelos NPCs
  if not (ghost and fantasma_vivo()) then return end
  local O = CO.outro
  -- lorde (ou qualquer grupo) em batalha com o outro jogador: entro ao lado dele
  if O and O.tipo == "batalha" and (O.a or 0) > 0 and O.a ~= V.ajudaA and not CO.batalha and not CO.espera and
     not CO.meuEstado and not CO.atacado and not CO.saque then
    V.ajudaA = O.a
    pcall(game.rest_for_hours, 0, 0, 0)
    local okA = pcall(coop_apoiar, 0)
    local m = CO.menu("menu_coop_espera_abrir")
    if okA and game.reg0 == 1 and m then
      pcall(game.display_message, TR(co_nomeJ() .. " foi atacado: voce entra na batalha ao lado dele!", co_nomeJ() .. " was attacked: you join the battle at his side!",
        co_nomeJ() .. " sald\196\177r\196\177ya u\196\159rad\196\177: sava\197\159a onun yan\196\177nda kat\196\177l\196\177yorsunuz!"), 0xFFAA33)
      log("saque em dupla: " .. co_nomeJ() .. " em batalha com " .. co_nome_party(O.a) .. "; entrei sozinho ao lado dele")
      pcall(game.jump_to_menu, m)
    end
    return
  end
  if V.papel ~= "ajudante" or CO.batalha or CO.espera then return end   -- so o exercito de quem ajudou e movido
  if agora - (V.gT or 0) < 200 then return end
  V.gT = agora
  local mp = game.const.p_main_party
  if not pcall(game.party_get_position, 0, ghost) then return end
  local gx, gy = game.pos0.o.x, game.pos0.o.y
  if not pcall(game.party_get_position, 0, mp) then return end
  local dx, dy = game.pos0.o.x - gx, game.pos0.o.y - gy
  local d = math.sqrt(dx * dx + dy * dy)
  if d > CO.VILA_RAIO_GRUDE then
    local k = (d > 0) and (CO.VILA_RAIO_GRUDE * 0.8 / d) or 0
    pcall(game.party_set_position, mp, game.pos.new({ o = vector3.new({ x = gx + dx * k, y = gy + dy * k, z = 0 }) }))
  end
end

-- v119c (teste de 15/12, 1h35): o lorde Chaurka Noyan veio atras de quem saqueava (pc2), mas no PC1 ele seguia o
-- fantasma do pc2, com o exercito grudado colado nele: encontrou o PC1 primeiro, o pc2 ficou bloqueado e o saque de
-- cada um terminou numa hora. Agora, grudado (ajudante), os NPCs NAO ENXERGAM o meu exercito: a cada 500 ms os grupos
-- perto de mim ignoram o jogador (party_ignore_player) e, se mesmo assim um encontro com um grupo comecar, ele e
-- desfeito sem tela (CO.grude_encontro_npc). So quem saqueia e atacado; a batalha dele me puxa (CO.grude_tick).
CO.VILA_RAIO_INVIS = 8            -- grupos ate esta distancia do exercito grudado nao o enxergam
function CO.grude_invisivel(V, agora)
  if V.papel ~= "ajudante" or CO.batalha then return end
  if agora - (V.invT or 0) < 500 then return end
  V.invT = agora
  local mp = game.const.p_main_party
  V.invLog = V.invLog or {}
  for _, e in ipairs(repLista) do
    local id = e.id
    if id ~= ghost and id ~= mp and CO.grupo_existe(id) then     -- v120g: a lista e revarrida a cada 5 s (grupo sumido = SCRIPT ERROR)
      local okD, d = pcall(game.store_distance_to_party_from_party, 0, id, mp)
      d = okD and tonumber(d) or 99
      if d < CO.VILA_RAIO_INVIS then
        pcall(game.party_ignore_player, id, 1)
        if not V.invLog[id] and d < 3 then
          V.invLog[id] = true
          log("saque em dupla: " .. co_nome_party(id) .. " passou perto do meu exercito grudado e nao o enxerga")
        end
      end
    end
  end
end

-- (coop_encontro) grudado, um grupo do mapa me encontrou (ou eu cliquei nele): desfeito sem tela; o saque volta.
-- true = bloquear. A cidade/vila (a tela de fim do meu saque) e o outro jogador passam normalmente
function CO.grude_encontro_npc(p1, p2)
  local V = CO.vilaDiv
  if not (V and V.papel == "ajudante" and CO.vila_grudado(V)) then return false end
  if p1 < 0 or (ghost and (p1 == ghost or p2 == ghost)) then return false end
  local F = CO.faixas2()
  if p1 >= F.centroIni and p1 <= F.centroFim then return false end
  pcall(game.party_ignore_player, p1, 2)
  local st, _, _, _, por = CO.vila_ler(V.v)
  if st == 1 and por == game.const.p_main_party and not CO.vilaRetomar then
    CO.vilaRetomar = { v = V.v, t = getTime() - CO.VILA_RETOMAR + 1000 }
  end
  log("saque em dupla: " .. co_nome_party(p1) .. " encontrou o meu exercito grudado; desfeito (so quem saqueia e atacado)")
  return true
end

-- v119: clicar no mapa durante o saque parava o descanso e o jogo largava o saque na hora seguinte. Agora abre a caixa
-- "continuar ou parar" (menu coop_vila_cancelar)
function CO.saque_cancelar_tick(agora)
  if not CO.vila_livre() or CO.vilaRetomar or CO.preso or (CO.vilaDiv and CO.vilaDiv.fase ~= "saqueando") then CO.scLivreT = nil; return end
  if agora - (CO.saqueIniT or -1e9) < 2500 or agora - (CO.scT or -1e9) < 250 then return end
  CO.scT = agora
  local sc = CO.script("script_coop_ler_descanso")
  if not (sc and pcall(game.call_script, sc)) then return end
  local v, livre, preso = co_num(game.reg3) or 0, co_num(game.reg4) == 1, co_num(game.reg5) or 0
  if v < 1 or not livre or preso ~= 0 then CO.scLivreT = nil; return end
  local st, _, _, _, por = CO.vila_ler(v)
  if not (st == 1 and por == game.const.p_main_party) then CO.scLivreT = nil; return end
  CO.scLivreT = CO.scLivreT or agora
  if agora - CO.scLivreT < 300 then return end            -- um quadro sem descanso nao conta
  CO.scLivreT = nil
  local m = CO.menu("menu_coop_vila_cancelar")
  if not m then return end
  game.s10 = CO.vila_nome(v)
  CO.saqueCancV = v
  log("saque: cliquei no mapa durante o saque de " .. game.s10 .. "; perguntando se continua")
  pcall(game.jump_to_menu, m)
end

-- (menu coop_vila_cancelar) s = 1 parar o saque, 0 continuar
function coop_vila_cancelar(s)
  local v = CO.saqueCancV
  CO.saqueCancV = nil
  CO.saqueIniT = getTime()
  if co_num(s) ~= 1 or not v then
    if v then log("saque: continuo saqueando " .. CO.vila_nome(v)) end
    return
  end
  local sp = CO.script("script_coop_saque_parar")
  if sp then pcall(game.call_script, sp, v) end
  local V = CO.vilaDiv
  if V and V.v == v then
    if V.dividido or V.papel == "ajudante" then CO.ev_enviar("vila_sair", v) end
    CO.vilaDiv = nil
  end
  local vila = CO.vila_nome(v)
  pcall(game.display_message, TR("Voce parou de saquear " .. vila .. ".", "You stopped looting " .. vila .. ".",
    vila .. " ya\196\159mas\196\177n\196\177 b\196\177rakt\196\177n\196\177z."), 0xFF6666)
  log("saque: parei de saquear " .. vila .. " (escolhi na caixa)")
end

-- doar tropas: so com os jogadores em paz (neutros ou aliados)
function coop_pode_doar()
  game.reg0 = 0
  local c = game.const
  local Q = c.trp_coop_outro_jogador
  if not Q then return end
  local pol = CO.politica_ler()
  local meu = (pol and co_num(pol[1]) and pol[1] > 0) and pol[1] or c.fac_player_faction
  local okF, dele = pcall(game.store_troop_faction, 0, Q)
  local S, O = c.fac_player_supporters_faction, c.fac_coop_outro_reino
  local ehReino = okF and ((dele >= S and dele <= (c.fac_kingdoms_end or 21) - 1) or dele == O)
  if not ehReino then game.reg0 = 1; return end
  local okR, r = pcall(game.store_relation, 0, meu, dele)
  if meu == dele or (okR and co_num(r) and r >= 0) then game.reg0 = 1 end
end

function coop_doacao_preparar()
  pcall(game.party_clear, game.const.p_temp_party)
end

-- de volta da tela de troca: o que ficou no grupo temporario vai para o outro jogador (herois voltam para mim)
function coop_doacao_enviar()
  local c = game.const
  local tmp, mp, F = c.p_temp_party, c.p_main_party, CO.faixas()
  if not tmp then return end
  local okN, nc = pcall(game.party_get_num_companions, 0, tmp)
  local okP, np = pcall(game.party_get_num_prisoners, 0, tmp)
  if (co_num(nc) or 0) + (co_num(np) or 0) <= 0 then return end
  local capT = (CO.outroCap and CO.outroCap[1]) or 9999
  local capP = (CO.outroCap and CO.outroCap[2]) or 9999
  local T, P, devolvidos, nT, nP = {}, {}, 0, 0, 0
  local _, ns = pcall(game.party_get_num_companion_stacks, 0, tmp)
  for s = 0, (co_num(ns) or 0) - 1 do
    local _, tr = pcall(game.party_stack_get_troop_id, 0, tmp, s)
    local _, sz = pcall(game.party_stack_get_size, 0, tmp, s)
    tr, sz = co_num(tr), co_num(sz) or 0
    if tr and sz > 0 then
      local heroi = (tr >= F.heroiIni and tr <= F.heroiFim) or tr == c.trp_player
      local vai = heroi and 0 or math.min(sz, capT - nT)
      if vai > 0 then T[#T + 1] = tr .. "." .. vai; nT = nT + vai end
      if sz - vai > 0 then pcall(game.party_add_members, mp, tr, sz - vai); devolvidos = devolvidos + (sz - vai) end
    end
  end
  local _, nps = pcall(game.party_get_num_prisoner_stacks, 0, tmp)
  for s = 0, (co_num(nps) or 0) - 1 do
    local _, tr = pcall(game.party_prisoner_stack_get_troop_id, 0, tmp, s)
    local _, sz = pcall(game.party_prisoner_stack_get_size, 0, tmp, s)
    tr, sz = co_num(tr), co_num(sz) or 0
    if tr and sz > 0 then
      local heroi = (tr >= F.heroiIni and tr <= F.heroiFim)
      local vai = heroi and 0 or math.min(sz, capP - nP)
      if vai > 0 then P[#P + 1] = tr .. "." .. vai; nP = nP + vai end
      if sz - vai > 0 then pcall(game.party_add_prisoners, mp, tr, sz - vai); devolvidos = devolvidos + (sz - vai) end
    end
  end
  pcall(game.party_clear, tmp)
  if nT + nP > 0 then CO.ev_enviar("doacao", "t:" .. table.concat(T, ",") .. "/p:" .. table.concat(P, ",")) end
  local msg = TR("Voce doou " .. nT .. " soldado(s) e " .. nP .. " prisioneiro(s) para " .. co_nomeJ() .. ".", "You gave " .. nT .. " soldier(s) and " .. nP .. " prisoner(s) to " .. co_nomeJ() .. ".",
      co_nomeJ() .. " oyuncusuna " .. nT .. " asker ve " .. nP .. " esir verdiniz.")
  if devolvidos > 0 then msg = msg .. " " .. devolvidos .. TR(" voltaram para voce (companheiros ou falta de espaco la).", " came back to you (companions, or no room there).",
      " size geri d\195\182nd\195\188 (yolda\197\159lar veya orada yer yok).") end
  pcall(game.display_message, msg, 0xFFAA33)
end

-- ---------- quem recebe ----------
-- v81: reg0 = 1 vai para o duelo; reg0 = 0 nao (recusei, ou ele ja tinha cancelado o convite)
function coop_duelo_responder(v)
  game.reg0 = 0
  if CO.atacado_cancelou() then return end
  CO.atacado = nil
  CO.ev_enviar("duelo_r", (co_num(v) == 1) and "1" or "0")
  if co_num(v) == 1 then CO.batalha_preparar("duelo"); game.reg0 = 1 end   -- v74: os dois vao para o duelo
end

-- v = 1: lutar; 0: fugir (perde 37% das tropas, 3% a menos por ponto de tatica)
-- v81: reg0 = 1 vai para a batalha; reg0 = 0 nao (fugi, ou ele ja tinha cancelado o ataque: nada acontece)
function coop_ataque_responder(v)
  game.reg0 = 0
  if CO.atacado_cancelou() then return end
  CO.atacado = nil
  if co_num(v) == 1 then
    CO.ev_enviar("ataque_r", "lutar:" .. CO.tamanho_batalha())   -- v81: leva o tamanho que eu escolhi
    CO.batalha_preparar()                      -- v60: os dois vao para a batalha no servidor
    game.reg0 = 1
    return
  end
  local c = game.const
  local mp, F = c.p_main_party, CO.faixas()
  local okS, tat = pcall(game.store_skill_level, 0, c.skl_tactics, c.trp_player)
  tat = okS and co_num(tat) or 0
  local pct = math.max(0, 37 - 3 * tat)
  local perdas = {}
  local _, ns = pcall(game.party_get_num_companion_stacks, 0, mp)
  for s = 0, (co_num(ns) or 0) - 1 do
    local _, tr = pcall(game.party_stack_get_troop_id, 0, mp, s)
    local _, sz = pcall(game.party_stack_get_size, 0, mp, s)
    tr, sz = co_num(tr), co_num(sz) or 0
    if tr and tr ~= c.trp_player and not (tr >= F.heroiIni and tr <= F.heroiFim) then
      local n = math.floor(sz * pct / 100)
      if n > 0 then perdas[#perdas + 1] = { tr, n } end
    end
  end
  local total = 0
  for _, x in ipairs(perdas) do pcall(game.party_remove_members, mp, x[1], x[2]); total = total + x[2] end
  pcall(game.display_message, TR("Voce fugiu das tropas de " .. co_nomeJ() .. " e perdeu " .. total .. " soldado(s) (" .. pct .. "%, tatica " .. tat .. ").", "You fled from " .. co_nomeJ() .. "'s troops and lost " .. total .. " soldier(s) (" .. pct .. "%, tactics " .. tat .. ").",
      co_nomeJ() .. " birliklerinden ka\195\167t\196\177n\196\177z ve " .. total .. " asker kaybettiniz (%" .. pct .. ", taktik " .. tat .. ")."), 0xFFAA33)
  CO.ev_enviar("ataque_r", "fugiu:" .. total)
  -- v59: quem fugiu fica livre na hora (sem o circulo e sem grupos parados), mesmo antes do outro sair do dialogo
  CO.livreAte = getTime() + 30000
  if CO.outro then CO.outro.restrito = false end
  CO.descongelar_todos()
end

-- no mapa: eventos que chegaram do outro jogador
function CO.ev_mapa(t)
  local cap1, cap2 = t:match("|cap|(%d+)|(%d+)")
  if cap1 then CO.outroCap = { tonumber(cap1), tonumber(cap2) } end
  local lan = t:match("|lan|([%d%.,]+)")
  if lan then CO.outroLan = lan end
  local eq = t:match("|eq|([%d,%-]+)")
  if eq then CO.outroEq = eq end
  local ts = t:match("|ts|([%d%.,]*)")                      -- v71: tropas dele que podem lutar
  if ts then CO.outroTs = ts end
  local cir = tonumber(t:match("|cir|(%d+)") or "")
  if cir then CO.outroCir = cir end
  local tipo, dados = CO.ev_ler(t)
  if not tipo then return end
  local nome = co_nomeJ()
  if tipo == "duelo" or tipo == "ataque" then
    if CO.saque and CO.saque.visto then
      -- v115: a tela de saque esta aberta: abrir outro menu por cima dela travou o jogo no teste. Abre ao fechar.
      CO.convitePend = { tipo = tipo, nome = nome }
      log("saque: convite de " .. tipo .. " chegou com a tela de saque aberta; abre quando ela fechar")
    else
      CO.convite_abrir(tipo, nome)
    end
  elseif tipo == "vas" then
    CO.vas_recebido(dados)                               -- v122
  elseif tipo == "vas_r" then
    if CO.espera == "vas" then CO.espera, CO.esperaResp = nil, nil end
    CO.vas_resposta(dados)
  elseif tipo == "cancelar" then
    if CO.convitePend then CO.convitePend = nil; log("saque: o convite guardado foi cancelado") end
    if CO.atacado then CO.atacado.cancelado = true end   -- v81: a vigia fecha a tela de resposta
  elseif tipo == "vila_div" or tipo == "vila_grudei" or tipo == "vila_fim" then
    CO.vila_evento(tipo, dados)                          -- v119: saque em dupla (fluxo novo)
  elseif tipo == "vila_sair" then
    local V = CO.vilaDiv
    if V and tonumber(dados) == V.v then
      V.saiu = true
      game.str_store_party_name(5, V.v)
      local vila = tostring(game.s5)
      if V.papel == "ajudante" and V.fase ~= "saqueando" then CO.vilaDiv = nil end
      if V.dividido then
        pcall(game.display_message, TR(nome .. " parou de saquear " .. vila .. ": o saque fica todo com voce.", nome .. " stopped looting " .. vila .. ": the loot is all yours.",
          nome .. ", " .. vila .. " ya\196\159mas\196\177n\196\177 b\196\177rakt\196\177: ganimetin hepsi sizin."), 0xFFAA33)
      elseif V.papel == "saqueador" then
        pcall(game.display_message, TR(nome .. " foi embora de " .. vila .. ".", nome .. " left " .. vila .. ".", nome .. ", " .. vila .. " k\195\182y\195\188nden ayr\196\177ld\196\177."), 0xFFAA33)
      end
      log("saque em dupla: " .. nome .. " saiu (vila " .. V.v .. ")")
    end
  elseif tipo == "ajuda" then
    -- v83: pedido para entrar na minha batalha, mas eu ja estou no mapa (a batalha acabou)
    CO.ev_enviar("ajuda_r", "nao")
    log("batalha conjunta: pedido recebido no mapa (minha batalha ja acabou)")
  elseif tipo == "doacao" then
    local c = game.const
    local mp = c.p_main_party
    local okC, capT = pcall(game.party_get_free_companions_capacity, 0, mp)
    local okP, capP = pcall(game.party_get_free_prisoners_capacity, 0, mp)
    capT, capP = okC and co_num(capT) or 9999, okP and co_num(capP) or 9999
    local nT, nP = 0, 0
    local tt, pp = (dados or ""):match("^t:([^/]*)/p:(.*)$")
    for str, ssz in (tt or ""):gmatch("(%d+)%.(%d+)") do
      local n = math.min(tonumber(ssz), capT - nT)
      if n > 0 then pcall(game.party_add_members, mp, tonumber(str), n); nT = nT + n end
    end
    for str, ssz in (pp or ""):gmatch("(%d+)%.(%d+)") do
      local n = math.min(tonumber(ssz), capP - nP)
      if n > 0 then pcall(game.party_add_prisoners, mp, tonumber(str), n); nP = nP + n end
    end
    pcall(game.display_message, TR(nome .. " doou " .. nT .. " soldado(s) e " .. nP .. " prisioneiro(s) para voce.", nome .. " gave you " .. nT .. " soldier(s) and " .. nP .. " prisoner(s).",
      nome .. " size " .. nT .. " asker ve " .. nP .. " esir verdi."), 0xFFAA33)
  elseif tipo == "duelo_r" or tipo == "ataque_r" then
    -- v76: a resposta chegou com quem desafiou JA NO MAPA (depois da conversa o jogo volta ao mapa e a tela de
    -- espera nem abre). Antes ela era jogada fora e quem desafiou nunca ia para o duelo: agora e tratada aqui.
    if tipo == "duelo_r" and CO.espera == "duelo" then
      CO.espera, CO.esperaResp = nil, nil
      if dados == "1" then
        pcall(game.display_message, nome .. TR(" aceitou o duelo! Preparando a arena...", " accepted the duel! Preparing the arena...", " d\195\188elloyu kabul etti! Arena haz\196\177rlan\196\177yor..."), 0xFFAA33)
        CO.batalha_preparar("duelo")
        local m = CO.menu("menu_coop_ir_batalha")       -- "Carregando batalha..." (salva no mapa e sai sozinho)
        if m then pcall(game.jump_to_menu, m) end
        log("batalha: " .. nome .. " aceitou o duelo; vou para a arena")
      else
        pcall(game.display_message, nome .. TR(" recusou o duelo.", " refused the duel.", " d\195\188elloyu reddetti."), 0xFFAA33)
      end
    elseif CO.espera then
      CO.esperaResp = { tipo = tipo, dados = dados }   -- v75: a tela de espera (ataque) usa quando abrir
    end
  elseif tipo == "pvpres" then
    -- v71 (PC2): resultado da batalha entre jogadores; aplicado quando o meu estado neste mundo estiver restaurado
    local R = CO.pvp_res_ler(dados)
    if R and CO.pvp_ja_aplicado(R.id) then
      CO.ev_enviar("pvpres_ok", R.id)
    elseif R then
      CO.pvpPend = R
      escrever(CO.PVP_PENDENTE, (tostring(dados):gsub("&", "\r\n")) .. "\r\n")
    end
  elseif tipo == "pvpres_ok" then
    if CO.pvpEnviar and tostring(dados) == tostring(CO.pvpEnviar.id) then
      CO.pvpEnviar = nil
      escrever(CO.PVP_CONFIRMADO, tostring(dados))
      log("batalha: o outro jogador aplicou o resultado")
    end
  elseif tipo == "preso_fim" then
    -- v71: o prisioneiro escapou (1 dia depois): aviso no relatorio de quem venceu
    -- v108: se fui eu que libertei, o aviso ja saiu
    if getTime() - (CO.libertouT or -1e9) > 60000 then
      local msg = nome .. TR(" fugiu.", " escaped.", " ka\195\167t\196\177.")
      pcall(game.display_message, msg, 0xFFAA33)
      pcall(game.display_log_message, msg, 0xFFAA33)
    end
  elseif tipo == "libertar" then
    -- v108: quem me prendeu me libertou (aba de prisioneiros): solto agora, como no fim das 24 h
    if CO.preso and not CO.preso.captorId then
      log("batalha: " .. nome .. " me libertou")
      CO.preso_soltar(true)
    end
  end
end

-- ---------- v59: relacoes pessoais = as do meu reino ----------
-- No jogo, quem e vassalo/rei tem com cada reino a mesma relacao do seu reino (guerra do reino = guerra dele). As
-- guerras com o reino do outro jogador chegam pelo resumo dele e nao passam pelos scripts do jogo; entao, nos dois PCs,
-- a cada 3 s a relacao pessoal (fac_player_faction) e igualada a do meu reino. Assim um feudo de um reino em guerra
-- com o meu aparece hostil (vermelho), e nao neutro.
function CO.vas_guerra(f, guerra)
  local okE, st = pcall(game.faction_get_slot, 0, f, 21)
  if not (okE and st == 0) then return end
  game.str_store_faction_name(5, f)
  local n = tostring(game.s5)
  pcall(game.display_message, guerra and TR("O seu reino agora esta em guerra com ", "Your realm is now at war with ", "Krall\196\177\196\159\196\177n\196\177z art\196\177k sava\197\159ta: ") .. n or
    TR("O seu reino agora esta em paz com ", "Your realm is now at peace with ", "Krall\196\177\196\159\196\177n\196\177z art\196\177k bar\196\177\197\159ta: ") .. n, guerra and 0xFF6666 or 0x66FF66)
end

function CO.relacoes_do_reino(reino)
  local c = game.const
  local S, O, fp = c.fac_player_supporters_faction, c.fac_coop_outro_reino, c.fac_player_faction
  reino = co_num(reino) or 0
  if reino <= 0 or not S then CO.relUlt, CO.relReino = nil, nil; return 0 end
  if CO.relReino ~= reino then CO.relUlt, CO.relReino = nil, reino end       -- v129
  local lista, n = {}, 0
  for f = S + 1, (c.fac_kingdoms_end or 21) - 1 do lista[#lista + 1] = f end
  if O then lista[#lista + 1] = O end
  if reino ~= S then lista[#lista + 1] = S end
  for _, f in ipairs(lista) do
    if f ~= reino then
      local okR, r = pcall(game.store_relation, 0, reino, f)
      local okP, rp = pcall(game.store_relation, 0, fp, f)
      if okR and co_num(r) and not (okP and rp == r) then pcall(game.set_relation, fp, f, co_num(r)); n = n + 1 end
      if reino == O and f ~= S and okR and co_num(r) then       -- v122: o jogo base usa as duas (aliados na batalha)
        local okS, rs = pcall(game.store_relation, 0, S, f)
        if not (okS and rs == r) then pcall(game.set_relation, S, f, co_num(r)) end
        -- v129: so avisa quando a relacao do REINO muda. Antes comparava com a minha relacao pessoal, que cai sozinha
        -- quando eu ataco alguem: saia "O seu reino agora esta em paz com..." sem nada ter mudado
        CO.relUlt = CO.relUlt or {}
        local antes = CO.relUlt[f]
        if antes == nil and okP and co_num(rp) then antes = rp < 0 end
        if antes ~= nil and antes ~= (r < 0) then CO.vas_guerra(f, r < 0) end
        CO.relUlt[f] = r < 0
      end
    end
  end
  do   -- v63: tambem quando o meu reino e o "sup" (eu sou o rei): nunca inimigo do proprio reino
    -- v72: como no jogo base: rei/rainha tem relacao 100 com o proprio reino; vassalo, pelo menos 12
    local minimo = (reino == S) and 100 or 12
    local okR, r = pcall(game.store_relation, 0, fp, reino)
    if okR and co_num(r) and r < minimo then pcall(game.set_relation, fp, reino, minimo); n = n + 1 end
  end
  return n
end

-- ---------- v129: ATAQUE A UM REINO EM PAZ (provocacao) ----------
-- No jogo base (script_diplomacy_party_attacks_neutral), quem ataca aldeoes, caravanas ou vilas de um reino em paz deixa
-- esse reino ressentido com o SEU reino por 30 dias. Todo dia ele pode declarar guerra (sorteio do jogo); se os 30 dias
-- passam sem resposta, o rei dele perde prestigio com os proprios lordes. Isso era anotado so no PC de quem atacou, e quem
-- decide a guerra e outro PC: o do rei (reino de um jogador) ou o do host (reino da IA). Agora o ataque vai para o PC que
-- decide: "|pv|id:tipo:reino que atacou:reino atacado,..." no batimento, repetido ate ele confirmar ("|pvr|id,...").
-- tipo 1 = provocacao; 2 = os 30 dias passaram sem resposta.
function CO.prov_estado()
  CO.prov = CO.prov or { fila = {}, visto = {}, conf = {}, n = 0, av = {} }
  return CO.prov
end

function CO.reino_npc(f)
  local c = game.const
  return f and f > (c.fac_player_supporters_faction or 14) and f < (c.fac_kingdoms_end or 21) or false
end

-- a diplomacia deste reino e decidida NESTE PC?
function CO.prov_minha(f)
  local c = game.const
  if f == c.fac_coop_outro_reino then return false end
  if CO.reino_npc(f) then return CO.meu_lado() == 0 end
  return true
end

function CO.prov_por(tipo, a, b)
  local V = CO.prov_estado()
  V.n = V.n + 1
  local id = string.format("%d%03d", math.floor(getTime()) % 100000000, V.n % 1000)
  V.fila[#V.fila + 1] = { id = id, txt = id .. ":" .. tipo .. ":" .. a .. ":" .. b }
  while #V.fila > 20 do table.remove(V.fila, 1) end
  CO.hb_escrever()
end

-- v133: DANO DE GUERRA (slots 140+ das faccoes): e com ele que cada reino decide se continua a guerra ou quer paz. So
-- era somado no PC onde a batalha, o saque ou a conquista aconteceu, e quem decide pode ser o outro. Agora vai para o
-- outro PC na mesma fila (tipo 3: a = quem causou, b = quem sofreu + 1000 * dano), somado por par a cada ~3 s.
function coop_dano(a, b, n)
  local ok, err = pcall(function()
    a, b, n = co_num(a) or -1, co_num(b) or -1, co_num(n) or 0
    if not CO.conectado or n <= 0 or a == b then return end
    local S = game.const.fac_player_supporters_faction
    if a == S or b == S then return end                              -- la o meu reino e o "outro": quem decide sou eu
    if not (CO.reino_npc(a) or CO.reino_npc(b)) then return end
    local V = CO.prov_estado()
    V.dano = V.dano or {}
    local k = a .. ":" .. b
    V.dano[k] = (V.dano[k] or 0) + n
  end)
  if not ok then log("diplomacia: erro no dano de guerra: " .. tostring(err)) end
end

function CO.dano_enviar()
  local V = CO.prov
  if not (V and V.dano and next(V.dano)) then return end
  for k, n in pairs(V.dano) do
    if #V.fila >= 16 then return end                                  -- o resto vai quando a fila andar
    local a, b = k:match("^(%d+):(%d+)$")
    V.dano[k] = nil
    CO.prov_por(3, tonumber(a), tonumber(b) + 1000 * n)
  end
end

function CO.dano_receber(a, bn)
  local n = math.floor(bn / 1000)
  local S = game.const.fac_player_supporters_faction
  local b = CO.tf(bn % 1000)
  local function vale(f) return f == S or CO.reino_npc(f) end
  if n <= 0 or a == b or not (vale(a) and vale(b)) then return end
  pcall(game.faction_set_slot, a, 140 + b - S, (CO.vas_slot_f(a, 140 + b - S) or 0) + n)
end

-- v133 (PC2): tregua, ressentimento e danos entre os reinos e o MEU reino nao cabem no mundo do host (la o meu reino fica
-- fora da faixa): iam embora a cada entrada no mundo. Agora ficam no meu arquivo deste mundo.
-- "reino:tregua dele:minha:ressentimento dele:meu:dano dele em mim:meu nele"
function CO.dipl_texto()
  local c, L = game.const, {}
  local S = c.fac_player_supporters_faction
  for f = S + 1, (c.fac_kingdoms_end or 21) - 1 do
    local v, tem = { f }, false
    for _, b in ipairs({ 120, 130, 140 }) do
      for _, x in ipairs({ CO.vas_slot_f(f, b) or 0, CO.vas_slot_f(S, b + f - S) or 0 }) do
        v[#v + 1] = x
        if x ~= 0 then tem = true end
      end
    end
    if tem then L[#L + 1] = table.concat(v, ":") end
  end
  return table.concat(L, ";")
end

-- a guerra ou paz de agora vem do mundo do host: tregua e ressentimento so valem em paz; danos, so em guerra
function CO.dipl_aplicar(txt)
  local c, n = game.const, 0
  local S = c.fac_player_supporters_faction
  local G = {}
  for ent in (tostring(txt or "") .. ";"):gmatch("([^;]*);") do
    local v = {}
    for x in ent:gmatch("%-?%d+") do v[#v + 1] = tonumber(x) end
    if #v == 7 then G[v[1]] = v end
  end
  for f = S + 1, (c.fac_kingdoms_end or 21) - 1 do
    local v = G[f] or { f, 0, 0, 0, 0, 0, 0 }
    local ok, r = pcall(game.store_relation, 0, S, f)
    local guerra = ok and (co_num(r) or 0) < 0
    for i, b in ipairs({ 120, 130, 140 }) do
      local vale = guerra == (b == 140)
      pcall(game.faction_set_slot, f, b, vale and v[2 * i] or 0)
      pcall(game.faction_set_slot, S, b + f - S, vale and v[2 * i + 1] or 0)
    end
    if G[f] then n = n + 1 end
  end
  return n
end

function CO.prov_texto()
  local V = CO.prov
  if not V then return "" end
  local L, C, agora = {}, {}, getTime()
  for _, x in ipairs(V.fila) do L[#L + 1] = x.txt end
  for i = #V.conf, 1, -1 do
    if agora - V.conf[i].t > 60000 then table.remove(V.conf, i) else C[#C + 1] = V.conf[i].id end
  end
  return (#L > 0 and ("|pv|" .. table.concat(L, ",")) or "") .. (#C > 0 and ("|pvr|" .. table.concat(C, ",")) or "")
end

function CO.prov_nome(f)
  game.str_store_faction_name(5, f)
  return tostring(game.s5)
end

-- chamado pelo modulo quando EU ataco alguem de um reino em paz (a = o meu reino, b = o reino atacado).
-- reg0 = 1: quem decide e o outro PC: o modulo nao anota nada aqui
function coop_provocou(a, b)
  game.reg0 = 0
  a, b = co_num(a) or -1, co_num(b) or -1
  local ok, err = pcall(function()
    if a == b or not CO.reino_npc(b) then
      if a == game.const.fac_coop_outro_reino then game.reg0 = 1 end
      return
    end
    local okR, r = pcall(game.store_relation, 0, a, b)
    local emGuerra = not okR or (co_num(r) or 0) < 0
    local minha = CO.prov_minha(a)
    if not minha then game.reg0 = 1 end
    if emGuerra or (minha and a == game.const.fac_player_supporters_faction and CO.vas_slot_f(a, 21) ~= 0) then return end
    if not (a == game.const.fac_player_supporters_faction or a == game.const.fac_coop_outro_reino or CO.reino_npc(a)) then return end
    if not minha then CO.prov_por(1, a, b) end
    local V, agora = CO.prov_estado(), getTime()
    log("diplomacia: ataquei " .. CO.prov_nome(b) .. " (em paz com " .. CO.prov_nome(a) .. "); quem decide a guerra e " ..
        (minha and "este PC" or "o outro PC"))
    if agora - (V.av[b] or -1e9) < 60000 then return end
    V.av[b] = agora
    local nb = CO.prov_nome(b)
    CO.vas_msg(TR(nb .. " esta ressentido com o seu ataque: pode declarar guerra ao seu reino ou deixar passar.",
      nb .. " resents your attack: it may declare war on your realm, or let it pass.",
      nb .. " sald\196\177r\196\177n\196\177za i\195\167erledi: krall\196\177\196\159\196\177n\196\177za sava\197\159 ilan edebilir ya da g\195\182rmezden gelebilir."), 0xFFAA33)
  end)
  if not ok then log("diplomacia: erro no ataque: " .. tostring(err)) end
end

-- chamado pelo modulo quando os 30 dias passam sem resposta (b = quem nao respondeu, a = quem provocou)
function coop_provocacao_fim(b, a)
  a, b = co_num(a) or -1, co_num(b) or -1
  local ok, err = pcall(function()
    if not CO.conectado then return end
    local okQ, fq = pcall(game.store_troop_faction, 0, game.const.trp_coop_outro_jogador)
    fq = okQ and co_num(fq) or -1
    if CO.prov_minha(a) and (fq == a or fq == b) then CO.prov_por(2, a, b) end
  end)
  if not ok then log("diplomacia: erro no fim do prazo: " .. tostring(err)) end
end

function CO.prov_receber(t)
  local conf = t:match("|pvr|([%d,]*)")
  if conf and CO.prov then
    for id in conf:gmatch("%d+") do
      for i = #CO.prov.fila, 1, -1 do if CO.prov.fila[i].id == id then table.remove(CO.prov.fila, i) end end
    end
  end
  local lista = t:match("|pv|([%d:,]*)")
  if not lista then return end
  local V = CO.prov_estado()
  for id, tipo, sa, sb in lista:gmatch("(%d+):(%d):(%d+):(%d+)") do
    local tem = false                                  -- confirma enquanto ele repetir
    for _, x in ipairs(V.conf) do if x.id == id then x.t = getTime(); tem = true end end
    if not tem then V.conf[#V.conf + 1] = { id = id, t = getTime() } end
    if not V.visto[id] then
      V.visto[id] = true
      local a, b = CO.tf(tonumber(sa)), CO.tf(tonumber(sb))
      if tipo == "3" then CO.dano_receber(a, tonumber(sb))            -- v133
      elseif tipo == "1" then CO.prov_aplicar(a, b) else CO.prov_ignorada(a, b) end
    end
  end
end

-- o outro jogador atacou o reino b, que estava em paz com a (o reino dele, decidido aqui)
function CO.prov_aplicar(a, b)
  if not (CO.prov_minha(a) and CO.reino_npc(b)) then return end
  local sc = CO.script("script_coop_provocacao")
  if not sc then log("diplomacia: falta script_coop_provocacao (msfiles antigo)"); return end
  local ok, err = pcall(game.call_script, sc, a, b)
  local r = ok and co_num(game.reg0) or -1
  local na, nb, nome = CO.prov_nome(a), CO.prov_nome(b), co_nomeJ()
  log("diplomacia: " .. nome .. " atacou " .. nb .. " em nome de " .. na .. ": " ..
      (({ [0] = "ja em guerra", [1] = "ressentimento novo (30 dias)", [2] = "ja estava ressentido", [3] = "havia tregua" })[r] or ("ERRO " .. tostring(err))))
  if r == 1 or r == 3 then
    CO.vas_msg(TR(nome .. " atacou " .. nb .. " sem guerra declarada: " .. nb .. " esta ressentido com " .. na .. " e pode declarar guerra ou deixar passar.",
      nome .. " attacked " .. nb .. " without a declaration of war: " .. nb .. " resents " .. na .. " and may declare war, or let it pass.",
      nome .. " sava\197\159 ilan\196\177 olmadan sald\196\177rd\196\177: " .. nb .. ". " .. na .. " krall\196\177\196\159\196\177na i\195\167erlediler; sava\197\159 ilan edebilir ya da g\195\182rmezden gelebilirler."), 0xFFAA33)
  end
end

-- os 30 dias passaram sem resposta: o rei de b perdeu prestigio (nos dois PCs)
function CO.prov_ignorada(a, b)
  if not CO.reino_npc(b) then return end
  -- reino da IA: o mundo que eu carreguei ja trazia este prazo e o jogo base daqui cuida dele
  if CO.reino_npc(a) and (CO.vas_slot_f(b, 130 + a - (game.const.fac_player_supporters_faction or 14)) or 0) > 0 then return end
  local sc = CO.script("script_coop_provocacao_ignorada")
  if sc then pcall(game.call_script, sc, b) end
  local na, nb = CO.prov_nome(a), CO.prov_nome(b)
  local rei = CO.vas_slot_f(b, 11) or -1
  if rei > 0 then game.str_store_troop_name(5, rei); rei = tostring(game.s5) else rei = nb end
  CO.vas_msg(TR(nb .. " nao respondeu aos ataques de " .. na .. ": " .. rei .. " perdeu prestigio com os seus lordes.",
    nb .. " did not respond to the attacks of " .. na .. ": " .. rei .. " lost face among the lords of the realm.",
    nb .. " sald\196\177r\196\177lara kar\197\159\196\177l\196\177k vermedi (" .. na .. "): " .. rei .. " lordlar\196\177n\196\177n g\195\182z\195\188nde itibar kaybetti."), 0xFFAA33)
end

function CO.relacoes_tick(agora)
  if agora - (CO.relT or 0) < 3000 then return end
  CO.relT = agora
  CO.dano_enviar()                                                  -- v133
  local pol = CO.politica_ler()
  if not pol then return end
  local n = CO.relacoes_do_reino(pol[1])
  if n > 0 then log("reinos: " .. n .. " relacao(oes) pessoal(is) acertada(s) com as do meu reino") end
end

-- =================================================================================
-- v122: VASSALAGEM ENTRE JOGADORES E MARECHAL
-- Conversa com o outro jogador (module_dialogs, coop_j_opcoes):
--   1 convidar para vassalo   (sou rei; ele nao esta em faccao nenhuma)           -> sim/nao no PC dele
--   2 oferecer cargo de marechal (sou rei; ele e meu vassalo e ainda nao e)       -> sim/nao no PC dele
--   3 acusar de traicao       (sou rei; ele e meu vassalo)                        -> sem resposta: esta expulso
--   4 pedir para ser vassalo  (ele e rei; eu nao estou em faccao nenhuma)         -> sim/nao no PC dele
--   5 abandonar a faccao      (sou vassalo dele)                                  -> sem resposta
-- Quem entra ou sai muda SO o proprio reino ($players_kingdom); o outro PC fica sabendo pelo resumo (|rk| k=).
-- Marechal: quem decide e o REI (slot 8 do reino dele, |rk| ma=). A campanha que cada um decide vai no |rk| (ms=) e
-- entra em decide_faction_ai do outro PC pelos slots 954/955 do lorde trp_coop_outro_jogador; os lordes seguem o grupo
-- dele porque slot_troop_leaded_party (10) desse lorde aponta para o fantasma. Ordens diretas a lordes: |rk| or=.
-- Expulsao: |rk| ex=1 enquanto ele ainda aparece como meu vassalo (nao se perde se ele estiver num menu/batalha).
-- Eventos: "vas" = "conv" | "pedir" | "mar" | "feudo:id"; resposta "vas_r" = "<o mesmo>=1" ou "=0".
-- =================================================================================
CO.vas = CO.vas or {}
CO.VAS_MODO = { conv = 5, pedir = 6, mar = 7, feudo = 8, paz = 9 }

function CO.vas_slot_f(f, s) local ok, v = pcall(game.faction_get_slot, 0, f, s); return ok and co_num(v) or nil end
function CO.vas_slot_t(t, s) local ok, v = pcall(game.troop_get_slot, 0, t, s); return ok and co_num(v) or nil end
function CO.vas_msg(txt, cor)
  -- v129: o display_log_message ja mostra na tela alem de guardar no diario (com os dois, o aviso saia repetido)
  if not pcall(game.display_log_message, txt, cor or 0xFFAA33) then pcall(game.display_message, txt, cor or 0xFFAA33) end
  log("vassalagem: " .. txt)
end

-- quem somos um para o outro
function CO.vas_sit()
  local c = game.const
  local S, O, P, Q = c.fac_player_supporters_faction, c.fac_coop_outro_reino, c.trp_player, c.trp_coop_outro_jogador
  if not (S and O and Q) then return nil end
  local pol = CO.politica_ler()
  if not pol then return nil end
  local k = co_num(pol[1]) or 0
  local okQ, fq = pcall(game.store_troop_faction, 0, Q)
  fq = okQ and co_num(fq) or -1
  local R = { k = k, fq = fq }
  R.euRei = k == S and CO.vas_slot_f(S, 21) == 0 and CO.vas_slot_f(S, 11) == P
  R.eleRei = CO.vas.eleRei == true and fq == O and CO.vas_slot_f(O, 21) == 0
  R.euLivre = k <= 0 and CO.vas_slot_f(S, 21) ~= 0
  -- so vale depois do primeiro resumo dele (antes disso nao sei em que faccao ele esta)
  R.eleLivre = CO.vas.k == 0 and CO.vas_slot_f(O, 21) ~= 0
  R.eleMeu = R.euRei and fq == S
  R.souDele = k == O
  R.marMeu, R.marDele = CO.vas_slot_f(S, 8), CO.vas_slot_f(O, 8)     -- marechal do meu reino / do reino dele
  return R
end

function CO.vas_pode(n)
  if not CO.conectado then return false end
  local R = CO.vas_sit()
  if not R then return false end
  local Q = game.const.trp_coop_outro_jogador
  if n == 1 then return R.euRei and R.eleLivre end
  if n == 2 then return R.eleMeu and R.marMeu ~= Q end
  if n == 3 then return R.eleMeu end
  if n == 4 then return R.eleRei and R.euLivre end
  if n == 5 then return R.souDele end
  if n == 6 then return R.euRei and R.eleRei and not CO.reis_guerra() end                       -- v129
  if n == 7 then return R.euRei and R.eleRei and CO.reis_guerra() and not CO.vas.pz end
  return false
end

-- ---------- v129: GUERRA E PAZ entre os reinos dos dois jogadores (os dois sao reis), pelo ministro ----------
-- Guerra: vale na hora, sem o outro aceitar. Paz: pedido; o outro ve um menu e aceita ou recusa. Nada disso usa os eventos
-- (que se perdem se ele estiver numa batalha): vai no resumo |rk|, repetido ate chegar:
--   gp=n:g  decisao numero n (1 guerra, 0 paz); vale a de numero maior, no empate a guerra
--   pz=id   peco paz; pn=id  o pedido id foi recusado (o aceite e a propria decisao gp=n:0)
CO.PAZ_ESPERA = 300000                               -- sem resposta em 5 min: o pedido cai
function CO.reis_guerra()
  local c = game.const
  local ok, r = pcall(game.store_relation, 0, c.fac_player_supporters_faction, c.fac_coop_outro_reino)
  return ok and (co_num(r) or 0) < 0 or false
end

function CO.reis_relacao(g)
  local c = game.const
  local r = (g == 1) and -40 or 0
  pcall(game.set_relation, c.fac_player_supporters_faction, c.fac_coop_outro_reino, r)
  pcall(game.set_relation, c.fac_player_faction, c.fac_coop_outro_reino, r)
end

-- decisao minha: vale ja aqui e vai no resumo
function CO.reis_decidir(g)
  local V, nome = CO.vas, co_nomeJ()
  V.gp = { n = ((V.gp and V.gp.n) or 0) + 1, g = g }
  V.pz, V.pazPed = nil, nil
  CO.reis_relacao(g)
  if g == 1 then
    CO.vas_msg(TR("Voce declarou guerra ao reino de " .. nome .. "!", "You declared war on " .. nome .. "'s realm!", nome .. " krall\196\177\196\159\196\177na sava\197\159 ilan ettiniz!"), 0xFF6666)
  else
    CO.vas_msg(TR("Voce aceitou a paz com o reino de " .. nome .. ".", "You accepted peace with " .. nome .. "'s realm.", nome .. " krall\196\177\196\159\196\177yla bar\196\177\197\159\196\177 kabul ettiniz."), 0x66FF66)
  end
  CO.vas_avisar()
end

function CO.reis_aplicar(d, R)
  local V, nome = CO.vas, co_nomeJ()
  if not (R.euRei and R.eleRei) then return end
  local n, g = tostring(d.gp or ""):match("^(%d+):([01])$")
  n, g = tonumber(n or ""), tonumber(g or "")
  local M = V.gp
  if n and (not M or n > M.n or (n == M.n and g > M.g)) then
    V.gp = { n = n, g = g }
    if CO.reis_guerra() ~= (g == 1) then
      CO.reis_relacao(g)
      if g == 1 then
        CO.vas_msg(TR(nome .. " declarou guerra ao seu reino!", nome .. " declared war on your realm!", nome .. " krall\196\177\196\159\196\177n\196\177za sava\197\159 ilan etti!"), 0xFF6666)
      else
        CO.vas_msg(TR(nome .. " aceitou: os dois reinos estao em paz.", nome .. " accepted: the two realms are at peace.", nome .. " kabul etti: iki krall\196\177k bar\196\177\197\159 i\195\167inde."), 0x66FF66)
      end
    end
    V.pz, V.pazPed = nil, nil
  end
  if V.pz and tonumber(d.pn) == V.pz.id then
    V.pz = nil
    CO.vas_msg(TR(nome .. " recusou a paz: a guerra continua.", nome .. " refused peace: the war goes on.", nome .. " bar\196\177\197\159\196\177 reddetti: sava\197\159 s\195\188r\195\188yor."), 0xFF6666)
  end
  local id = tonumber(d.pz)
  if id and id ~= V.pazVisto and CO.reis_guerra() then
    V.pazVisto, V.pazPed, V.pazAberto = id, id, nil
    log("vassalagem: " .. nome .. " pediu paz (" .. id .. ")")
  elseif not id then
    V.pazPed, V.pazNao = nil, nil
    local A = CO.atacado
    if A and A.tipo == "vas" and A.modo == CO.VAS_MODO.paz then A.cancelado = true end
  end
end

function CO.reis_tick(agora, R)
  local V = CO.vas
  if not (R.euRei and R.eleRei) then V.gp, V.pz, V.pazPed, V.pazNao = nil, nil, nil, nil; return end
  -- a relacao tem que bater com a decisao; se caiu aqui por um ataque meu durante a paz, isso e uma nova guerra
  if V.gp and (V.gp.g == 1) ~= CO.reis_guerra() then
    if V.gp.g == 1 then CO.reis_relacao(1) else CO.reis_decidir(1) end
  end
  if V.pz and agora - V.pz.t > CO.PAZ_ESPERA then
    V.pz = nil
    CO.vas_msg(co_nomeJ() .. TR(" nao respondeu ao pedido de paz.", " did not answer your peace offer.", " bar\196\177\197\159 teklifinize cevap vermedi."))
  end
  if not (V.pazPed and V.pazAberto ~= V.pazPed) then return end
  if CO.espera or CO.batalha or CO.dl or (CO.saque and CO.saque.visto) then return end      -- depois
  if CO.atacado then                                   -- outra tela dele aberta: espera (sobra antiga nao prende)
    V.pazT = V.pazT or agora
    if agora - V.pazT < 10000 then return end
  end
  V.pazT, V.pazAberto = nil, V.pazPed
  CO.vas_abrir(co_nomeJ(), "paz:" .. V.pazPed)
end

function coop_vas_pode(n)
  local ok, r = pcall(CO.vas_pode, co_num(n))
  if not ok then aviso_unico("vaspode", "vassalagem: erro ao ver as opcoes: " .. tostring(r)) end
  game.reg0 = (ok and r) and 1 or 0
end

-- o meu resumo vai de novo ja no proximo batimento (nao espera 1 s)
function CO.vas_avisar() CO.rkT = -100000; ultimoEnvio = 0 end

function CO.vas_entrar()
  local sc = CO.script("script_coop_vassalo_entrar")
  if not sc then log("vassalagem: falta script_coop_vassalo_entrar (msfiles antigo)"); return false end
  local ok, err = pcall(game.call_script, sc)
  if not ok then log("vassalagem: erro ao entrar: " .. tostring(err)); return false end
  CO.vas.marFui = false
  local nome, reino = co_nomeJ(), tostring(CO.reino_do_outro() or "")
  CO.vas_msg(TR("Voce agora e vassalo de " .. nome .. " (" .. reino .. ").", "You are now a vassal of " .. nome .. " (" .. reino .. ").",
    "Art\196\177k " .. nome .. " vasal\196\177s\196\177n\196\177z (" .. reino .. ")."), 0x66FF66)
  CO.vas_avisar()
  return true
end

function CO.vas_sair(motivo)
  local sc = CO.script("script_coop_vassalo_sair")
  if not (sc and pcall(game.call_script, sc)) then log("vassalagem: erro ao sair do reino"); return false end
  CO.vas.marFui = false
  local nome = co_nomeJ()
  if motivo == "traicao" then
    CO.vas_msg(TR(nome .. " acusou voce de traicao: voce foi expulso do reino e perdeu os seus feudos.",
      nome .. " accused you of treason: you were banished from the realm and lost your fiefs.",
      nome .. " sizi ihanetle su\195\167lad\196\177: krall\196\177ktan kovuldunuz ve topraklar\196\177n\196\177z\196\177 kaybettiniz."), 0xFF6666)
  elseif motivo == "fim" then
    CO.vas_msg(TR("O reino de " .. nome .. " acabou: voce esta livre do seu juramento.", nome .. "'s realm is no more: you are free from your oath.",
      nome .. " krall\196\177\196\159\196\177 y\196\177k\196\177ld\196\177: yemininizden kurtuldunuz."), 0xFFAA33)
  else
    CO.vas_msg(TR("Voce abandonou o reino de " .. nome .. ".", "You left " .. nome .. "'s realm.", nome .. " krall\196\177\196\159\196\177ndan ayr\196\177ld\196\177n\196\177z."), 0xFFAA33)
  end
  CO.vas_avisar()
  return true
end

-- clique no dialogo
function CO.vas_fazer(n)
  if not CO.vas_pode(n) then
    pcall(game.display_message, TR("Isso nao e mais possivel.", "That is no longer possible.", "Bu art\196\177k m\195\188mk\195\188n de\196\159il."), 0xFFAA33)
    return
  end
  local nome = co_nomeJ()
  if n == 1 or n == 2 or n == 4 then
    CO.espera, CO.esperaT, CO.esperaResp = "vas", getTime(), nil
    CO.vas.pedi = ({ [1] = "conv", [2] = "mar", [4] = "pedir" })[n]
    CO.ev_enviar("vas", CO.vas.pedi)
    game.s12 = TR("Esperando a resposta de " .. nome .. "...", "Waiting for " .. nome .. " to answer...", nome .. " cevab\196\177 bekleniyor...")
    pcall(game.display_message, game.s12, 0xFFAA33)
  elseif n == 3 then
    CO.vas_expulsar()
  elseif n == 5 then
    CO.vas_sair("abandono")
  elseif n == 6 then                                   -- v129
    CO.reis_decidir(1)
  elseif n == 7 then
    CO.vas.pz = { id = math.floor(getTime()) % 100000000 + 1, t = getTime() }
    CO.vas_msg(TR("O pedido de paz foi enviado a " .. nome .. ".", "Your peace offer was sent to " .. nome .. ".", "Bar\196\177\197\159 teklifiniz g\195\182nderildi: " .. nome .. "."))
    CO.vas_avisar()
  end
end

function coop_vas_fazer(n)
  local ok, err = pcall(CO.vas_fazer, co_num(n))
  if not ok then log("vassalagem: erro na opcao " .. tostring(n) .. ": " .. tostring(err)) end
end

function CO.marechal_definir(reino, quem)
  local sc = CO.script("script_coop_marechal_definir")
  local ok, err = false, "sem script"
  if sc then ok, err = pcall(game.call_script, sc, reino, quem) end
  if not ok then log("marechal: erro ao definir: " .. tostring(err)) end
  return ok
end

function CO.vas_expulsar()
  local c = game.const
  pcall(game.troop_set_slot, c.trp_coop_outro_jogador, 953, 1)        -- vai no |rk| (ex=1) ate ele sair
  if CO.vas_slot_f(c.fac_player_supporters_faction, 8) == c.trp_coop_outro_jogador then
    CO.marechal_definir(c.fac_player_supporters_faction, c.trp_player)
  end
  local nome = co_nomeJ()
  CO.vas_msg(TR("Voce acusou " .. nome .. " de traicao e o expulsou do seu reino.", "You accused " .. nome .. " of treason and banished them from your realm.",
    nome .. " oyuncusunu ihanetle su\195\167lay\196\177p krall\196\177\196\159\196\177n\196\177zdan kovdunuz."), 0xFF6666)
  CO.vas_avisar()
end

-- ---------- quem recebe o pedido ----------
function CO.vas_pedido_vale(dados)
  local R = CO.vas_sit()
  if not R then return false end
  local tipo, id = tostring(dados):match("^(%a+):?(%d*)$")
  if tipo == "conv" then return R.eleRei and R.euLivre, tipo end
  if tipo == "pedir" then return R.euRei and R.eleLivre, tipo end
  if tipo == "mar" then return R.souDele, tipo end
  if tipo == "paz" then                                -- v129
    return R.euRei and R.eleRei and CO.reis_guerra() and tonumber(id) == CO.vas.pazPed, tipo, tonumber(id)
  end
  if tipo == "feudo" then
    id = tonumber(id)
    local F = CO.faixas2()
    return R.eleMeu and id ~= nil and id >= F.centroIni and id <= F.centroFim, tipo, id
  end
  return false
end

function CO.vas_recebido(dados)
  local vale, tipo = CO.vas_pedido_vale(dados)
  if not vale then
    log("vassalagem: pedido '" .. tostring(dados) .. "' nao vale mais; respondo nao")
    if tipo ~= "feudo" then CO.ev_enviar("vas_r", tostring(dados) .. "=0") end
    return
  end
  if CO.saque and CO.saque.visto then
    CO.convitePend = { tipo = "vas", nome = co_nomeJ(), dados = dados }
  else
    CO.vas_abrir(co_nomeJ(), dados)
  end
end

function CO.vas_abrir(nome, dados)
  local _, tipo, id = CO.vas_pedido_vale(dados)
  local m = CO.menu("menu_coop_convite_vassalo")
  if not (m and tipo) then return end
  CO.atacado = { tipo = "vas", dados = dados, modo = CO.VAS_MODO[tipo], nome = nome, id = id }
  pcall(game.jump_to_menu, m)
end

-- entrada do menu: reg0 = modo da tela (5 a 8), s10 = ele, s11 = reino ou feudo
function coop_vas_modo()
  game.reg0 = 0
  local A = CO.atacado
  if not (A and A.tipo == "vas") then return end
  local c = game.const
  if A.modo == 8 then game.str_store_party_name(11, A.id) else game.str_store_faction_name(11, c.fac_coop_outro_reino) end
  game.s10 = A.nome or co_nomeJ()
  game.reg0 = A.modo or 0
end

function CO.vas_responder(v)
  if CO.atacado_cancelou() then return end
  local A = CO.atacado
  CO.atacado = nil
  if not (A and A.tipo == "vas") then return end
  local sim = v == 1
  local c = game.const
  local vale, tipo, id = CO.vas_pedido_vale(A.dados)
  if sim and not vale then
    sim = false
    pcall(game.display_message, TR("Isso nao e mais possivel.", "That is no longer possible.", "Bu art\196\177k m\195\188mk\195\188n de\196\159il."), 0xFFAA33)
  end
  if tipo == "paz" then                                -- v129: o aceite e a decisao de paz; a recusa vai no resumo
    CO.vas.pazPed = nil
    if sim then CO.reis_decidir(0)
    elseif vale then
      CO.vas.pazNao = id
      CO.vas_msg(TR("Voce recusou a paz com o reino de " .. A.nome .. ".", "You refused peace with " .. A.nome .. "'s realm.", A.nome .. " krall\196\177\196\159\196\177yla bar\196\177\197\159\196\177 reddettiniz."))
      CO.vas_avisar()
    end
    return
  end
  if sim and tipo == "conv" then sim = CO.vas_entrar() end
  if sim and tipo == "feudo" then CO.dar_centro(id, c.trp_coop_outro_jogador, c.fac_player_supporters_faction); CO.vas_avisar() end
  CO.ev_enviar("vas_r", A.dados .. "=" .. (sim and "1" or "0"))
end

function coop_vas_responder(v)
  local ok, err = pcall(CO.vas_responder, co_num(v))
  if not ok then log("vassalagem: erro ao responder: " .. tostring(err)) end
  game.reg0 = 0                                        -- volta ao mapa (reg0 = 1 seria "Carregando batalha...")
end

-- ---------- quem pediu recebe a resposta ----------
function CO.vas_resposta(dados)
  local tipo, id, r = tostring(dados):match("^(%a+):?(%d*)=(%d)$")
  if not tipo then return end
  if tipo ~= "feudo" then
    if CO.vas.pedi ~= tipo then log("vassalagem: resposta '" .. dados .. "' sem pedido meu: ignorada"); return end
    CO.vas.pedi = nil
  end
  local nome, c = co_nomeJ(), game.const
  if r ~= "1" then
    if tipo == "feudo" then
      game.str_store_party_name(5, tonumber(id))
      CO.vas_msg(TR(nome .. " nao concedeu a voce: " .. tostring(game.s5) .. ".", nome .. " did not grant you " .. tostring(game.s5) .. ".",
        nome .. " size vermedi: " .. tostring(game.s5) .. "."))
      CO.vas.negado = tonumber(id)                            -- v125: o menu abre no mapa (vas_tick)
    else
      CO.vas_msg(nome .. TR(" recusou a sua proposta.", " refused your proposal.", " teklifinizi reddetti."))
    end
    return
  end
  if tipo == "pedir" then
    CO.vas_entrar()
  elseif tipo == "mar" then
    local R = CO.vas_sit()
    if R and R.eleMeu and CO.marechal_definir(c.fac_player_supporters_faction, c.trp_coop_outro_jogador) then
      CO.vas_msg(TR(nome .. " aceitou: agora e o marechal do seu reino.", nome .. " accepted and is now the marshal of your realm.",
        nome .. " kabul etti: art\196\177k krall\196\177\196\159\196\177n\196\177z\196\177n mare\197\159ali."), 0x66FF66)
      CO.vas_avisar()
    end
  elseif tipo == "feudo" then
    game.str_store_party_name(5, tonumber(id))
    CO.vas_msg(TR(nome .. " concedeu a voce: " .. tostring(game.s5) .. ".", nome .. " granted you " .. tostring(game.s5) .. ".",
      nome .. " size verdi: " .. tostring(game.s5) .. "."), 0x66FF66)
  end                                                  -- "conv": o aviso sai quando o resumo dele chegar (vas_mudou)
end

-- ---------- v125: o rei negou o feudo que eu tomei: aceitar, sair devolvendo os feudos, ou trair e virar rei ----------
-- Traicao: o meu PC muda na hora (script_coop_vassalo_trair) e o |rk| leva tr=1 ate o dele responder tv=1; enquanto isso
-- (CO.vas.trai) o resumo atrasado do rei nao toma os feudos de volta nem repoe a paz.
function CO.vas_negado_vale(id)
  local R = CO.vas_sit()
  if not (id and R and R.souDele) then return false end
  local c = game.const
  local okF, f = pcall(game.store_faction_of_party, 0, id)
  local okL, l = pcall(game.party_get_slot, 0, id, 7)
  return okF and f == c.fac_coop_outro_reino and okL and l ~= c.trp_player
end

function CO.vas_negado_abrir()
  local id, m = CO.vas.negado, CO.menu("menu_coop_feudo_negado")
  if not (m and CO.vas_negado_vale(id)) then CO.vas.negado = nil; return end
  if CO.espera or CO.batalha or (CO.saque and CO.saque.visto) then return end      -- depois
  if CO.atacado then                                   -- outra tela dele abrindo agora: espera (sobra antiga nao prende)
    CO.vas.negadoT = CO.vas.negadoT or getTime()
    if getTime() - CO.vas.negadoT < 10000 then return end
  end
  CO.vas.negadoT = nil
  CO.vas.negado, CO.vas.negadoId = nil, id
  log("vassalagem: feudo " .. id .. " negado: menu de escolha")
  pcall(game.jump_to_menu, m)
end

function coop_feudo_info()
  game.reg0 = 0
  local id = CO.vas.negadoId
  if not CO.vas_negado_vale(id) then return end
  game.s10 = co_nomeJ()
  game.str_store_party_name(11, id)
  game.reg0 = 1
end

function CO.vas_trair(id)
  local c = game.const
  local sc = CO.script("script_coop_vassalo_trair")
  if not sc then log("vassalagem: falta script_coop_vassalo_trair (msfiles antigo)"); return false end
  local ok, err = pcall(game.call_script, sc, id)
  if not ok then log("vassalagem: erro ao trair: " .. tostring(err)); return false end
  local agora, F, meus, n = getTime(), CO.faixas2(), {}, 0
  for x = F.centroIni, F.centroFim do
    local okL, l = pcall(game.party_get_slot, 0, x, 7)
    if okL and l == c.trp_player then meus[x] = true; CO.ganhoT[x] = agora; n = n + 1 end
  end
  CO.vas.trai, CO.vas.marFui, CO.vasTomei, CO.vas.pedirFeudo = meus, false, {}, nil
  local nome = co_nomeJ()
  CO.vas_msg(TR("Voce traiu " .. nome .. " e agora governa o seu proprio reino, com " .. n .. " feudo(s). Os dois reinos estao em guerra!",
    "You betrayed " .. nome .. " and now rule your own realm, with " .. n .. " fief(s). The two realms are at war!",
    nome .. " h\195\188k\195\188mdar\196\177na ihanet ettiniz; art\196\177k " .. n .. " topra\196\159\196\177n\196\177zla kendi krall\196\177\196\159\196\177n\196\177z\196\177 y\195\182netiyorsunuz. \196\176ki krall\196\177k sava\197\159ta!"), 0xFF6666)
  CO.vas_avisar()
  return true
end

function coop_feudo_escolher(n)
  local ok, err = pcall(function()
    local id = CO.vas.negadoId
    CO.vas.negadoId = nil
    if not CO.vas_negado_vale(id) then log("vassalagem: a escolha do feudo negado nao vale mais"); return end
    n = co_num(n)
    log("vassalagem: feudo negado: escolha " .. tostring(n))
    if n == 2 then CO.vas_sair("abandono") elseif n == 3 then CO.vas_trair(id) end
  end)
  if not ok then log("vassalagem: erro na escolha do feudo negado: " .. tostring(err)) end
end

-- fim do vas_aplicar: a traicao de um chega ao outro
function CO.vas_traicao_aplicar(d)
  local c = game.const
  local S, O, Q = c.fac_player_supporters_faction, c.fac_coop_outro_reino, c.trp_coop_outro_jogador
  if d.tv == "1" and CO.vas.trai then CO.vas.trai = nil; log("vassalagem: o rei ja sabe da traicao") end
  if d.tr == "1" then
    if not CO.vas.traiVisto then
      CO.vas.traiVisto, CO.vas.traiu = true, true
      CO.vasTomei = {}
      pcall(game.set_relation, S, O, -40)
      pcall(game.set_relation, c.fac_player_faction, O, -40)
      local nome = co_nomeJ()
      CO.vas_msg(TR(nome .. " traiu voce: ficou com os feudos, virou rei e os dois reinos estao em guerra!",
        nome .. " betrayed you: kept the fiefs, became a ruler, and the two realms are at war!",
        nome .. " size ihanet etti: topraklar\196\177 elinde tuttu, h\195\188k\195\188mdar oldu ve iki krall\196\177k sava\197\159ta!"), 0xFF6666)
      CO.vas_avisar()
    end
  else
    CO.vas.traiVisto = nil
  end
end

-- ---------- resumo |rk| ----------
CO.vasTomei = {}                -- feudos que EU tomei para o reino dele: id -> { ate = ms }
function CO.vas_montar(L, agora)
  local c = game.const
  local S, O, P, Q = c.fac_player_supporters_faction, c.fac_coop_outro_reino, c.trp_player, c.trp_coop_outro_jogador
  local R = CO.vas_sit()
  if not R then return end
  L[#L + 1] = "rei=" .. (R.euRei and 1 or 0)
  L[#L + 1] = "ma=" .. (CO.vas_slot_f(S, 8) or -1)
  if CO.vas.trai then L[#L + 1] = "tr=1" end                  -- v125
  if CO.vas.traiVisto then L[#L + 1] = "tv=1" end
  if R.euRei and R.eleRei then                                -- v129
    if CO.vas.gp then L[#L + 1] = "gp=" .. CO.vas.gp.n .. ":" .. CO.vas.gp.g end
    if CO.vas.pz then L[#L + 1] = "pz=" .. CO.vas.pz.id end
    if CO.vas.pazNao then L[#L + 1] = "pn=" .. CO.vas.pazNao end
  end
  if R.fq == S and CO.vas_slot_t(Q, 953) == 1 then L[#L + 1] = "ex=1" end
  local sc = CO.script("script_coop_marechal_ler")
  if sc and pcall(game.call_script, sc) then
    local est, alvo = co_num(game.reg0) or 0, co_num(game.reg1) or -1
    L[#L + 1] = "ms=" .. est .. ":" .. (est == 0 and -1 or CO.alvo_dono(alvo, false))
  end
  -- ordens diretas a lordes do meu reino (48 h, como no jogo base)
  if R.k == S or R.k == O then
    local okH, h = pcall(game.store_current_hours, 0)
    h = okH and co_num(h) or nil
    local T, F = {}, CO.faixas()
    if h then
      for t = F.heroiIni, F.damaIni - 1 do
        local okF, f = pcall(game.store_troop_faction, 0, t)
        local p = okF and f == R.k and CO.vas_slot_t(t, 10) or -1
        if p and p > 0 then
          local okA, viva = pcall(game.party_is_active, p)
          if okA and viva == true then
            local function s(n) local ok, v = pcall(game.party_get_slot, 0, p, n); return ok and co_num(v) or 0 end
            local hora, tipo = s(247), s(245)
            if s(244) == P and hora > 0 and h - hora <= 48 and tipo ~= 0 then
              T[#T + 1] = t .. ":" .. tipo .. ":" .. CO.alvo_dono(s(246), false) .. ":" .. math.max(0, h - hora)      -- v135: idade, nao a hora
            end
          end
        end
      end
    end
    if #T > 0 then L[#L + 1] = "or=" .. table.concat(T, ",") end
  end
  -- cidades/castelos que eu tomei para o reino dele (slot 953 do lugar: 1 tomei, 2 tomei e pedi para mim)
  if R.souDele then
    for id = c.p_town_1 or 1, (c.p_village_1 or 1) - 1 do
      local ok, v = pcall(game.party_get_slot, 0, id, 953)
      v = ok and co_num(v) or 0
      if v == 1 or v == 2 then
        CO.vasTomei[id] = { ate = agora + 60000 }
        if v == 2 then CO.vas.pedirFeudo = id end
        pcall(game.party_set_slot, id, 953, 0)
      end
    end
    local T = {}
    for id, x in pairs(CO.vasTomei) do
      local ok, f = pcall(game.store_faction_of_party, 0, id)
      if x.ate < agora or not (ok and f == O) then CO.vasTomei[id] = nil else T[#T + 1] = id end
    end
    table.sort(T)
    if #T > 0 then L[#L + 1] = "to=" .. table.concat(T, ",") end
  end
end

-- d = campos do resumo do outro jogador; chamada no fim do rk_aplicar
function CO.vas_aplicar(d)
  local c = game.const
  local S, O, P, Q = c.fac_player_supporters_faction, c.fac_coop_outro_reino, c.trp_player, c.trp_coop_outro_jogador
  CO.vas.k, CO.vas.eleRei = co_num(d.k), d.rei == "1"
  CO.vas_traicao_aplicar(d)                                   -- v125
  local R = CO.vas_sit()
  if not R then return end
  CO.reis_aplicar(d, R)                                       -- v129
  -- fui expulso
  if d.ex == "1" and R.souDele then CO.vas_sair("traicao"); return end
  if R.fq ~= S and CO.vas_slot_t(Q, 953) == 1 then pcall(game.troop_set_slot, Q, 953, 0) end
  -- marechal do reino dele (quem decide e o rei)
  local ma = co_num(d.ma)
  if ma and co_num(d.st) == 0 then
    ma = CO.tt(ma)
    if ma == P and not R.souDele then ma = -1 end      -- ja sai do reino; ele ainda nao soube
    if CO.vas_slot_f(O, 8) ~= ma then CO.marechal_definir(O, ma) end
    local sou = ma == P
    if sou and not CO.vas.marFui then
      CO.vas_msg(TR("Voce agora e o marechal de ", "You are now the marshal of ", "Art\196\177k mare\197\159alsiniz: ") .. tostring(d.fn or "") ..
        TR(". Fale com um lorde do reino para comecar uma campanha.", ". Talk to a lord of the realm to start a campaign.",
           ". Sefer ba\197\159latmak i\195\167in krall\196\177\196\159\196\177n bir lorduyla konu\197\159un."), 0x66FF66)
    elseif not sou and CO.vas.marFui and R.souDele then
      CO.vas_msg(TR("Voce nao e mais o marechal do reino.", "You are no longer the marshal of the realm.", "Art\196\177k krall\196\177\196\159\196\177n mare\197\159ali de\196\159ilsiniz."))
    end
    CO.vas.marFui = sou
  end
  -- a campanha que ele decidiu
  local est, alvo = tostring(d.ms or ""):match("^(%-?%d+):(%-?%d+)$")
  if est then
    est, alvo = tonumber(est), CO.alvo_local(tonumber(alvo), c.p_main_party) or -1
    local sc = CO.script("script_coop_marechal_ordem")
    if sc then
      if CO.vas.est ~= est then log("marechal: campanha decidida pelo outro jogador: estado " .. est .. ", alvo " .. alvo) end
      CO.vas.est = est
      pcall(game.call_script, sc, est, alvo)
    end
  end
  -- ordens diretas dele a lordes do nosso reino
  local reino = (R.fq == S and S) or (R.souDele and O) or (R.fq == O and O) or nil
  local so = reino and CO.script("script_coop_ordem_lorde")
  if so then
    local okH, minhaH = pcall(game.store_current_hours, 0)
    minhaH = okH and co_num(minhaH) or 0
    for st, stp, sal, sh in tostring(d["or"] or ""):gmatch("(%d+):(%-?%d+):(%-?%d+):(%d+)") do
      -- v135: vem a idade da ordem (h); a hora e a do MEU relogio. A idade so cresce com o tempo DELE: a mesma ordem
      -- repetida nao pode parecer nova quando so o meu tempo anda
      local t, tp, hora = tonumber(st), tonumber(stp), math.max(1, minhaH - tonumber(sh))
      local V = CO.ordVista[t]
      local ch = stp .. ":" .. sal
      if V and V.ch == ch and tonumber(sh) >= V.id then hora = V.hora else CO.ordVista[t] = { ch = ch, hora = hora } end
      CO.ordVista[t].id = tonumber(sh)
      local al = CO.alvo_local(tonumber(sal), c.p_main_party) or -1
      local okF, f = pcall(game.store_troop_faction, 0, t)
      local p = okF and f == reino and CO.vas_slot_t(t, 10) or -1
      if p and p > 0 then
        local okA, viva = pcall(game.party_is_active, p)
        local function s(n) local ok, v = pcall(game.party_get_slot, 0, p, n); return ok and co_num(v) or 0 end
        if okA and viva == true and (hora > s(247) or (hora == s(247) and s(244) == Q and (tp ~= s(245) or al ~= s(246)))) then
          pcall(game.call_script, so, p, tp, al, hora)
          log("marechal: ordem do outro jogador para o lorde " .. t .. ": tipo " .. tp .. ", alvo " .. al)
        end
      end
    end
  end
  -- ele tomou uma cidade/castelo para o meu reino
  if R.eleMeu then
    for sid in tostring(d.to or ""):gmatch("(%d+)") do
      local id = tonumber(sid)
      local F = CO.faixas2()
      local okF, f = pcall(game.store_faction_of_party, 0, id)
      if id >= F.centroIni and id <= F.centroFim and okF and f ~= S and not CO.vasTomei[id] then
        CO.vasTomei[id] = { ate = getTime() + 60000 }  -- uma vez so: se for perdido logo depois, nao volta
        CO.vas_tomou(id)
      end
    end
    for id, x in pairs(CO.vasTomei) do if x.ate < getTime() then CO.vasTomei[id] = nil end end
  end
end

CO.ordVista = {}      -- v135: lorde -> ordem do outro jogador ja vista { ch, hora no meu relogio, id = idade }

-- (rei) o meu vassalo tomou o lugar id: passa ao meu reino, sem dono (eu decido, pelo ministro ou no pedido dele)
function CO.vas_tomou(id)
  local S = game.const.fac_player_supporters_faction
  local sF = CO.script("script_give_center_to_faction")
  if not (sF and pcall(game.call_script, sF, id, S)) then pcall(game.party_set_faction, id, S) end
  game.str_store_party_name(5, id)
  CO.vas_msg(TR(co_nomeJ() .. " tomou " .. tostring(game.s5) .. " para o seu reino!", co_nomeJ() .. " captured " .. tostring(game.s5) .. " for your realm!",
    co_nomeJ() .. " krall\196\177\196\159\196\177n\196\177z i\195\167in " .. tostring(game.s5) .. " yerini ele ge\195\167irdi!"), 0x66FF66)
end

-- a cada 1 s, no mapa
function CO.vas_tick(agora)
  if agora - (CO.vas.t or 0) < 1000 then return end
  CO.vas.t = agora
  local c = game.const
  local S, O, P, Q = c.fac_player_supporters_faction, c.fac_coop_outro_reino, c.trp_player, c.trp_coop_outro_jogador
  local R = CO.vas_sit()
  -- v124: sou vassalo do outro jogador: o reino dele fica vermelho aqui tambem; fora disso continua preto
  if R and CO.corVerm ~= R.souDele then
    CO.corVerm = R.souDele
    pcall(game.faction_set_color, O, CO.corVerm and CO.COR_MEU or CO.COR_OUTRO)
    log("reinos: cor do reino do outro jogador: " .. (CO.corVerm and "vermelho (sou vassalo dele)" or "preto"))
  end
  if not (R and CO.vas.k) then return end               -- espera o primeiro resumo dele
  CO.reis_tick(agora, R)                               -- v129
  -- pedido sem resposta (a tela de espera nem sempre abre depois da conversa: aqui tambem expira)
  if CO.espera == "vas" and agora - (CO.esperaT or agora) > 90000 then
    pcall(game.display_message, co_nomeJ() .. TR(" nao respondeu.", " did not answer.", " cevap vermedi."), 0xFFAA33)
    CO.ev_enviar("cancelar", "vas")
    CO.espera, CO.esperaResp, CO.vas.pedi = nil, nil, nil
  end
  -- rei e vassalo nunca sao inimigos (o resumo atrasado de um podia repor a relacao antiga)
  if R.eleMeu or R.souDele then
    local sc = CO.script("script_coop_vassalo_relacao")
    if sc then pcall(game.call_script, sc, 12) end
  end
  -- o grupo que o lorde dele lidera: o fantasma, enquanto ele e marechal (os lordes seguem esse grupo)
  local grupo = ((R.marMeu == Q or R.marDele == Q) and ghost and fantasma_vivo()) and ghost or -1
  if CO.vas_slot_t(Q, 10) ~= grupo then
    pcall(game.troop_set_slot, Q, 10, grupo)
    if grupo > 0 then pcall(game.party_set_marshall, grupo, 1) end
    log("marechal: grupo do outro jogador para os lordes: " .. grupo)
  end
  -- (rei) ele entrou ou saiu do meu reino
  if CO.vas.eraMeu ~= nil and CO.vas.eraMeu ~= R.eleMeu and R.euRei then
    local nome = co_nomeJ()
    if R.eleMeu then
      CO.vas_msg(TR(nome .. " agora e seu vassalo.", nome .. " is now your vassal.", nome .. " art\196\177k vasal\196\177n\196\177z."), 0x66FF66)
    elseif not CO.vas.expulsei and not CO.vas.traiu then
      CO.vas_msg(TR(nome .. " abandonou o seu reino.", nome .. " left your realm.", nome .. " krall\196\177\196\159\196\177n\196\177zdan ayr\196\177ld\196\177."), 0xFF6666)
    end
  end
  CO.vas.eraMeu = R.eleMeu
  if R.eleMeu then CO.vas.traiu = nil end
  if CO.vas.negado then CO.vas_negado_abrir() end             -- v125
  CO.vas.expulsei = CO.vas_slot_t(Q, 953) == 1
  if R.euRei and not R.eleMeu and R.marMeu == Q then CO.marechal_definir(S, P) end   -- saiu: o rei volta a ser o marechal
  -- (vassalo) o reino dele acabou
  if R.souDele and not R.eleRei then
    CO.vas.semRei = CO.vas.semRei or agora
    if agora - CO.vas.semRei > 10000 then CO.vas.semRei = nil; CO.vas_sair("fim") end
  else
    CO.vas.semRei = nil
  end
  -- (vassalo) tomei um lugar e pedi para mim: o rei decide num sim/nao
  local pf = CO.vas.pedirFeudo
  if pf and R.souDele and not CO.espera and agora - (CO.vas.feudoT or agora) >= 3000 then
    CO.vas.pedirFeudo, CO.vas.feudoT = nil, nil
    CO.ev_enviar("vas", "feudo:" .. pf)
  elseif pf then
    CO.vas.feudoT = CO.vas.feudoT or agora              -- 3 s: o feudo chega antes (|rk| to=)
  end
end

-- ---------- preso perto de quem me abordou ----------
function CO.restricao_tick(agora)
  if not (CO.outro and CO.outro.restrito and ghost and fantasma_vivo()) then return end
  local mp = game.const.p_main_party
  if not pcall(game.party_get_position, 0, ghost) then return end
  local gx, gy = game.pos0.o.x, game.pos0.o.y
  if not pcall(game.party_get_position, 0, mp) then return end
  local dx, dy = game.pos0.o.x - gx, game.pos0.o.y - gy
  local d = math.sqrt(dx * dx + dy * dy)
  if d > CO.RAIO_PRESO then
    local x, y = gx + dx / d * CO.RAIO_PRESO, gy + dy / d * CO.RAIO_PRESO
    pcall(game.party_set_position, mp, game.pos.new({ o = vector3.new({ x = x, y = y, z = 0 }) }))
  end
  -- ninguem me ataca enquanto isso: os grupos perto ficam parados (voltam ao normal quando acabar)
  if agora - (CO.presoT or 0) > 1500 then
    CO.presoT = agora
    local maxFixa = rep_max_fixa() or 239
    for id = maxFixa + 1, maxFixa + 900 do
      if id ~= ghost and not CO.congelados[id] then
        local okA, viva = pcall(game.party_is_active, id)
        if okA and viva == true and co_dist2(id, mp) < 6 * 6 then CO.congelar(id) end
      end
    end
  end
end

-- ---------------------------------------------------------------------------------
-- v60 (fase A): BATALHA ENTRE JOGADORES no servidor dedicado do WSE2
-- Quando um ataque e aceito: o PC1 (host) pede ao auxiliar para abrir o servidor (porta 7240, senha coop) e salva o
-- mundo; os dois saem do mundo ("Ir para a batalha") e, no menu principal, conectam sozinhos (PC1 em 127.0.0.1,
-- PC2 no IP do host). A missao coop_pvp avisa o Lua ao comecar; ao voltar ao menu depois dela, o host fecha o servidor
-- e os dois voltam ao mundo pelo lobby (por enquanto a mao).
-- ---------------------------------------------------------------------------------
CO.batalha = nil
CO.BAT_PORTA, CO.BAT_SENHA = 7240, ""          -- v61: sem senha (com senha a conexao automatica nao entra)

function CO.batalha_preparar(tipo)
  local papel = (ultimoStatus and ultimoStatus.role) or "host"
  local duelo = (tipo == "duelo")
  -- v65: direto para o menu "Carregando batalha..." (coop_ir_batalha): ele salva e sai sozinho. O save fica nesse
  -- menu, mas ao carregar o save ele volta ao mapa na hora (o Lua novo nao tem batalha em andamento)
  CO.batalha = { papel = papel, fase = "ir", tent = 0, duelo = duelo }
  CO.saindo = true                                   -- o "fim" do host nao abre o menu de saida no PC2
  local okSq, sq = pcall(CO.saque_meu)                -- v116b: eu estava saqueando uma vila? (decide no resultado)
  CO.saqueAntes = (okSq and sq) and { v = sq, t = getTime() } or nil
  if CO.saqueAntes then log("saque: entrei na batalha saqueando a vila " .. sq) end
  game.s10 = tostring(ghostNome or TR("o outro jogador", "the other player", "di\196\159er oyuncu"))
  -- v98: a batalha normal (ataque no mapa) tambem; a conjunta e o cerco continuam no servidor
  local normal = (tipo == nil) and not CO.conj and CO.bl_ativo()
  -- v106: a conjunta (ajudar ou enfrentar o outro jogador, bandidos na vila, cerco) tambem na mesma janela
  local conjLoc = (tipo == "conj") and CO.conj and CO.bl_ativo() and
                  (CO.conj.modo == nil or CO.conj.modo == "campo" or PVP.PONTOS[CO.conj.modo] ~= nil)
  if (duelo and CO.dl_ativo()) or normal or conjLoc then
    -- v96: duelo na mesma janela (sem servidor, sem copia do jogo)
    CO.batalha.loc = true
    local cj = conjLoc and CO.conj or nil
    CO.conj = nil
    CO.dl_preparar(CO.batalha, normal or conjLoc, cj)
    return
  end
  if papel == "host" then
    local cena = duelo and CO.duelo_cena() or CO.pvp_cena()
    if tipo == "conj" and CO.conj and CO.conj.cena and CO.conj.cena ~= "" and not CO.conj.cena:match("^#") then
      cena = CO.conj.cena                              -- v85/v86: cerco e vila na mesma cena da batalha nativa
    end
    log("batalha: cena " .. cena .. ((tipo == "conj" and CO.conj) and (" (modo " .. tostring(CO.conj.modo) .. ")") or ""))
    local okD, errD = pcall(CO.pvp_dados_escrever, cena, duelo)
    if not okD then log("batalha: erro nos dados para o servidor: " .. tostring(errD)) end
    enviar_comando("batalha_servidor|" .. CO.BAT_PORTA .. "|" .. cena)
    log("batalha: pedi o servidor ao auxiliar (cena " .. cena .. ")")
  else
    log("batalha: vou para o servidor do host")
  end
end

-- v65: cena da batalha pelo terreno onde o PC1 esta (estepe/deserto -> estepe; o resto -> planicie)
function CO.pvp_cena()
  local ok, t = pcall(game.party_get_current_terrain, 0, game.const.p_main_party)
  t = ok and co_num(t) or 3
  if t == 2 or t == 5 or t == 10 or t == 13 then return "random_multi_steppe_medium" end
  return "random_multi_plain_medium"
end

-- v81: tamanho da batalha entre jogadores = o que QUEM FOI ATACADO escolheu (150, 120, 95, 75, 50 ou 30; padrao 150).
-- Vai junto com a resposta "ataque_r lutar:N" (o host pode ser quem atacou).
function CO.tamanho_batalha()
  local t = tonumber(CO.batalhaTam or "") or 150
  return math.max(30, math.min(150, math.floor(t)))
end

-- v74: cena do DUELO: campo de treino pelo terreno onde o PC1 esta. Neve -> o de Vaegir (training_ground_ranged_melee_3,
-- "Kar"); deserto -> o do sul, terra dos Sarranidas (_4); o resto (verde) -> o de Swadia (_2, perto de Uxkhal/Praven)
function CO.duelo_cena()
  local ok, t = pcall(game.party_get_current_terrain, 0, game.const.p_main_party)
  t = ok and co_num(t) or 3
  if t == 4 or t == 12 then return "training_ground_ranged_melee_3" end      -- neve, floresta de neve
  if t == 5 or t == 13 then return "training_ground_ranged_melee_4" end      -- deserto, floresta do deserto
  return "training_ground_ranged_melee_2"
end

-- v65: meu equipamento (9 espacos: 4 armas, cabeca, corpo, pes, maos, cavalo), -1 = vazio
function CO.meu_eq()
  local t, P = {}, game.const.trp_player
  for s = 0, 8 do
    local ok, it = pcall(game.troop_get_inventory_slot, 0, P, s)
    t[#t + 1] = tostring((ok and co_num(it)) or -1)
  end
  return table.concat(t, ",")
end

-- v65: dados da batalha para o servidor (lado 0 = PC1, lado 1 = PC2)
function CO.pvp_dados_escrever(cena, duelo)
  local c = game.const
  game.str_store_troop_name(5, c.trp_player)
  local L = {
    "cena=" .. cena,
    "duelo=" .. (duelo and 1 or 0),                       -- v74
    "tam=" .. CO.tamanho_batalha(),                        -- v79: nunca menos de 150
    "l0nome=" .. tostring(game.s5 or ""):gsub("[\r\n=]", " "),
    "l0eq=" .. CO.meu_eq(),
    "l0tp=" .. CO.pilhas(c.p_main_party, true),          -- v71: so quem pode lutar (feridos ficam de fora)
    "l0cir=" .. CO.minha_cirurgia(),
    "l1nome=" .. tostring(ghostNome or ""):gsub("[\r\n=]", " "),
    "l1eq=" .. tostring(CO.outroEq or ""),
    "l1tp=" .. tostring(CO.outroTs or CO.ghTp or ""),
    "l1cir=" .. tostring(CO.outroCir or 0),
    "mundo=" .. tostring(CO.mundo_id("host")),
  }
  -- v70: bandeira de cada um (indice a partir de 0; o icone do mapa vem de CO.bandeira_icone)
  local ia = c.icon_banner_01 or 46
  local okB, prop = pcall(game.troop_get_slot, 0, c.trp_player, CO.BAN_SLOT)
  local meuIcone = okB and CO.bandeira_icone(prop) or 0
  local outroIcone = co_num(CO.ghBan) or 0
  L[#L + 1] = "l0ban=" .. ((meuIcone > 0) and (meuIcone - ia) or -1)
  L[#L + 1] = "l1ban=" .. ((outroIcone > 0) and (outroIcone - ia) or -1)
  -- v83: batalha CONJUNTA: lado 2 = o grupo NPC; time 0 = quem estava na batalha (ini), time 1 = o NPC; quem entrou
  -- fica no time do lado que escolheu. As tropas de quem estava na batalha sao as que sobraram nela.
  local C = (not duelo) and CO.conj
  if C then
    local ini = tonumber(C.ini) or 0
    local outro = 1 - ini
    if ini == 1 and C.ftp then
      for i, v in ipairs(L) do if v:match("^l1tp=") then L[i] = "l1tp=" .. C.ftp end end
    end
    local ntp = tostring(C.ntp or "")
    -- v85/v86: em todas as etapas do cerco quem atacou e o time 1 e os defensores o time 0 (como no jogo base)
    local tF = (C.modo == "cerco" or C.modo == "saida" or C.modo == "sala" or C.modo == "praca") and not C.def and 1 or 0
    if C.def then L[#L + 1] = "def=1" end                       -- v129
    L[#L + 1] = "conj=1"
    L[#L + 1] = "modo=" .. tostring(C.modo or "campo")
    L[#L + 1] = "tipo=" .. tostring(C.tipo or "grupo")
    L[#L + 1] = "npc=" .. tostring(C.npc)
    L[#L + 1] = "ini=" .. ini
    L[#L + 1] = "l2nome=" .. tostring(C.nomeN or "Inimigos"):gsub("[\r\n=]", " ")
    L[#L + 1] = "l2tp=" .. ntp
    L[#L + 1] = "l2cir=0"
    L[#L + 1] = "l2ban=-1"
    L[#L + 1] = "l" .. ini .. "time=" .. tF
    L[#L + 1] = "l" .. outro .. "time=" .. ((C.apoio == "jog") and tF or (1 - tF))
    L[#L + 1] = "l2time=" .. (1 - tF)
    log("batalha conjunta: dados para o servidor: comecou o lado " .. ini .. ", o outro " ..
        ((C.apoio == "jog") and "ajuda" or "luta contra") .. " (com " .. tostring(C.nomeN) .. "); tropas do NPC " .. ntp)
  end
  CO.conj = nil
  escrever("coop_pvp_dados.txt", table.concat(L, "\r\n") .. "\r\n")
  log("batalha: dados para o servidor: PC1 " .. #(CO.pilhas(c.p_main_party)) .. " / PC2 " .. #(tostring(CO.ghTp or "")) ..
      " caracteres de tropas; equipamento do PC2 " .. ((CO.outroEq and CO.outroEq ~= "") and "recebido" or "AUSENTE"))
end

-- ---------------------------------------------------------------------------------
-- v71: RESULTADO DA BATALHA ENTRE JOGADORES NO MUNDO
-- O servidor grava coop_pvp_resultado.txt (no PC1). O PC1, ao voltar ao mundo, aplica o lado 0, salva e manda o
-- resultado ao PC2 (evento "pvpres", repetido a cada 25 s ate o "pvpres_ok"). O PC2 aplica o lado 1 depois de
-- restaurar o estado dele neste mundo. Cada PC guarda o id ja aplicado (coop_pvp_aplicado.txt): nunca aplica 2 vezes.
--  * Baixas como no jogo base: mortos saem, feridos ficam feridos. Vencedor: XP pelos inimigos caidos e os feridos do
--    perdedor viram prisioneiros (nao na fuga).
--  * Fuga: quem fugiu perde fuga_pct% das tropas (e fuga_moral de moral). Nao e derrota.
--  * Derrota: tropas e prisioneiros zerados, companheiros espalhados nas tavernas, -20% do ouro, 10% de chance de
--    perder uma peca da armadura, 3 itens do inventario. Preso (33%): 1 dia junto do vencedor, sem poder agir; depois
--    aparece no feudo mais perto do vencedor (ou na cidade amiga mais perto). Solto: feudo mais perto do vencedor ou,
--    sem feudo, a ~7 unidades dele (da para ver, nao para alcancar).
-- ---------------------------------------------------------------------------------
CO.PVP_RES, CO.PVP_APLICADO = "coop_pvp_resultado.txt", "coop_pvp_aplicado.txt"
CO.PVP_PENDENTE, CO.PVP_PRESO = "coop_pvp_pendente.txt", "coop_pvp_preso.txt"
CO.PVP_CONFIRMADO = "coop_pvp_confirmado.txt"         -- v72 (PC1): ultimo resultado que o PC2 confirmou

-- "k=v" por linha (arquivo) ou separado por & (evento) -> tabela
function CO.pvp_res_ler(txt)
  local R = {}
  for k, v in tostring(txt or ""):gmatch("([%w_]+)=([^\r\n&]*)") do R[k] = v end
  if not R.id or R.id == "" then return nil end
  return R
end

function CO.pvp_compacto(R)
  local L = {}
  for k, v in pairs(R) do L[#L + 1] = k .. "=" .. (tostring(v):gsub("[|&\r\n]", " ")) end
  return table.concat(L, "&")
end

local function pvp_lista_ler(s)
  local L = {}
  for str, ssz in tostring(s or ""):gmatch("(%d+)%.(%d+)") do L[#L + 1] = { tonumber(str), tonumber(ssz) } end
  return L
end

function CO.pvp_ja_aplicado(id)
  return aparar(ler(CO.PVP_APLICADO) or "") == tostring(id)
end

local function pvp_pos(id)
  if not pcall(game.party_get_position, 0, id) then return nil end
  return game.pos0.o.x, game.pos0.o.y
end

local function pvp_ir(id, x, y)
  pcall(game.party_set_position, id, game.pos.new({ o = vector3.new({ x = x, y = y, z = 0 }) }))
end

-- onde esta o vencedor: a party do outro jogador, se existe; senao onde eu estou (a batalha foi aqui)
local function pvp_pos_vencedor()
  if ghost and fantasma_vivo() then
    local x, y = pvp_pos(ghost)
    if x then return x, y end
  end
  return pvp_pos(game.const.p_main_party)
end

-- meu feudo (cidade ou castelo) mais perto de (x, y)
function CO.pvp_feudo_perto(x, y)
  local c = game.const
  local ini, fim = c.p_town_1, c.p_village_1
  if not (ini and fim and x) then return nil end
  local melhor, md = nil, 1e18
  for id = ini, fim - 1 do
    local ok, lorde = pcall(game.party_get_slot, 0, id, 7)          -- slot_town_lord
    if ok and lorde == c.trp_player then
      local px, py = pvp_pos(id)
      if px then
        local d = (px - x) ^ 2 + (py - y) ^ 2
        if d < md then melhor, md = id, d end
      end
    end
  end
  return melhor
end

-- cidade mais perto de (x, y) cujo reino nao esta em guerra comigo
function CO.pvp_cidade_amiga_perto(x, y)
  local c = game.const
  local ini, fim = c.p_town_1, c.p_castle_1
  if not (ini and fim and x) then return nil end
  local melhor, md = nil, 1e18
  for id = ini, fim - 1 do
    local okF, fac = pcall(game.store_faction_of_party, 0, id)
    local okR, rel = pcall(game.store_relation, 0, okF and fac or -1, c.fac_player_faction)
    if okF and okR and (co_num(rel) or -1) >= 0 then
      local px, py = pvp_pos(id)
      if px then
        local d = (px - x) ^ 2 + (py - y) ^ 2
        if d < md then melhor, md = id, d end
      end
    end
  end
  return melhor
end

local function pvp_nome_party(id)
  pcall(game.str_store_party_name, 5, id)
  return tostring(game.s5 or "?")
end

-- derrotado e solto: feudo mais perto do vencedor; sem feudo, a ~7 unidades dele, em terra
function CO.pvp_reposicionar()
  local mp = game.const.p_main_party
  local wx, wy = pvp_pos_vencedor()
  if not wx then return "" end
  local feudo = CO.pvp_feudo_perto(wx, wy)
  if feudo then
    pcall(game.party_relocate_near_party, mp, feudo, 1)
    return TR("Voce reapareceu em ", "You reappeared at ", "Yeniden ortaya \195\167\196\177kt\196\177\196\159\196\177n\196\177z yer: ") .. pvp_nome_party(feudo) .. "."
  end
  local function terreno_ok()
    local ok, t = pcall(game.party_get_current_terrain, 0, mp)
    t = ok and co_num(t)
    return t ~= nil and t ~= 0 and t ~= 1 and t ~= 8 and t ~= 9 and t ~= 15   -- agua, montanha, rio, mar
  end
  for _ = 1, 24 do
    local a = math.random() * 2 * math.pi
    pvp_ir(mp, wx + 7 * math.cos(a), wy + 7 * math.sin(a))
    if terreno_ok() then return TR("Voce reapareceu longe das tropas de " .. co_nomeJ() .. ".", "You reappeared far from " .. co_nomeJ() .. "'s troops.",
      co_nomeJ() .. " birliklerinden uzakta yeniden ortaya \195\167\196\177kt\196\177n\196\177z.") end
  end
  pvp_ir(mp, wx + 7, wy)
  return TR("Voce reapareceu longe das tropas de " .. co_nomeJ() .. ".", "You reappeared far from " .. co_nomeJ() .. "'s troops.",
      co_nomeJ() .. " birliklerinden uzakta yeniden ortaya \195\167\196\177kt\196\177n\196\177z.")
end

-- companheiro sai da party e vai para a taverna de uma cidade qualquer (como no jogo base depois de uma derrota)
local function pvp_espalhar(h)
  local c = game.const
  local ini, fim = c.p_town_1, c.p_castle_1
  local cidade = ini
  for _ = 1, 50 do
    cidade = math.random(ini, fim - 1)
    local _, casa = pcall(game.troop_get_slot, 0, h, 60)              -- slot_troop_home
    local _, primeira = pcall(game.troop_get_slot, 0, h, 59)          -- slot_troop_first_encountered
    if cidade ~= casa and cidade ~= primeira then break end
  end
  pcall(game.troop_set_health, h, 100)
  pcall(game.troop_set_slot, h, 12, cidade)                          -- slot_troop_cur_center
  pcall(game.troop_set_slot, h, 82, 1)                               -- slot_troop_playerparty_history = scattered
  pcall(game.troop_set_slot, h, 81, 0)                               -- slot_troop_turned_down_twice
  pcall(game.troop_set_slot, h, 2, 0)                                -- slot_troop_occupation
end

local function pvp_item_nome(it)
  pcall(game.str_store_item_name, 5, it)
  return tostring(game.s5 or "?")
end

-- aplica o resultado ao MEU lado. data = hora do jogo agora
function CO.pvp_aplicar(R, lado, data)
  if tostring(R.conj) == "1" then                     -- v83: batalha conjunta
    local r = CO.conj_aplicar(R, lado, data)
    pcall(CO.saque_pos_batalha, nil)                   -- v116b: continua se ainda estou na vila
    -- v119: saque em dupla comecando (vitoria contra o lorde durante o saque): o saque volta so depois da decisao
    local V, Rt = CO.vilaDiv, CO.vilaRetomar
    if V and V.fase == "decidir" and Rt and Rt.v == V.v then CO.vilaRetomar = nil end
    return r
  end
  local c = game.const
  local mp, P, F = c.p_main_party, c.trp_player, CO.faixas()
  local outro = 1 - lado
  local venc = tonumber(R.vencedor) or -1
  local fugiu = tonumber(R.fugiu or "")
  local nomeO = R["l" .. outro .. "nome"]
  if not nomeO or nomeO == "" then nomeO = co_nomeJ() end
  -- v74: DUELO: sem punicao. Os dois ganham 64 de XP; o perdedor volta com 15% de vida e o vencedor com a vida
  -- que tinha antes (a batalha no servidor nao mexe na vida do mundo)
  if tostring(R.duelo) == "1" then
    pcall(game.add_xp_to_troop, 64, P)
    local txt
    if venc == lado then
      txt = TR("Voce venceu o duelo contra " .. nomeO .. "! Ganhou 64 de experiencia.", "You won the duel against " .. nomeO .. "! You gained 64 experience.",
      nomeO .. " ile d\195\188elloyu kazand\196\177n\196\177z! 64 deneyim kazand\196\177n\196\177z.")
    elseif venc == outro then
      pcall(game.troop_set_health, P, 15)
      txt = TR((fugiu == lado and "Voce desistiu do duelo contra " or "Voce perdeu o duelo contra ") .. nomeO ..
            ". Ganhou 64 de experiencia e voltou com 15% de vida.",
            (fugiu == lado and "You gave up the duel against " or "You lost the duel against ") .. nomeO ..
            ". You gained 64 experience and came back with 15% health.",
      (fugiu == lado and (nomeO .. " ile d\195\188ellodan vazge\195\167tiniz") or (nomeO .. " ile d\195\188elloyu kaybettiniz")) ..
            ". 64 deneyim kazand\196\177n\196\177z ve %15 canla d\195\182nd\195\188n\195\188z.")
    else
      txt = TR("O duelo contra " .. nomeO .. " acabou sem vencedor. Ganhou 64 de experiencia.", "The duel against " .. nomeO .. " ended without a winner. You gained 64 experience.",
      nomeO .. " ile d\195\188ello kazanans\196\177z bitti. 64 deneyim kazand\196\177n\196\177z.")
    end
    pcall(game.display_message, txt, 0x66FF66)
    pcall(game.display_log_message, txt, 0x66FF66)
    log("batalha: resultado do duelo aplicado (lado " .. lado .. "): " .. txt)
    pcall(CO.saque_pos_batalha, false)                 -- v116b: duelo nao tem punicao: o saque continua
    return
  end
  local derrotado = (venc == outro) and (R.motivo == "exercito" or R.motivo == "saiu")
  local function heroi(tr) return tr == P or (tr >= F.heroiIni and tr <= F.heroiFim) end
  local M = {}
  if derrotado then
    -- 1) tropas, companheiros e prisioneiros
    local tirar, comps = {}, 0
    local _, ns = pcall(game.party_get_num_companion_stacks, 0, mp)
    for s = 0, (co_num(ns) or 0) - 1 do
      local _, tr = pcall(game.party_stack_get_troop_id, 0, mp, s)
      local _, sz = pcall(game.party_stack_get_size, 0, mp, s)
      tr, sz = co_num(tr), co_num(sz) or 0
      if tr and tr ~= P and sz > 0 then tirar[#tirar + 1] = { tr, sz } end
    end
    local nT = 0
    for _, x in ipairs(tirar) do
      if x[1] >= F.heroiIni and x[1] <= F.compFim then pvp_espalhar(x[1]); comps = comps + 1 else nT = nT + x[2] end
      pcall(game.party_remove_members, mp, x[1], x[2])
    end
    tirar = {}
    local _, np = pcall(game.party_get_num_prisoner_stacks, 0, mp)
    for s = 0, (co_num(np) or 0) - 1 do
      local _, tr = pcall(game.party_prisoner_stack_get_troop_id, 0, mp, s)
      local _, sz = pcall(game.party_prisoner_stack_get_size, 0, mp, s)
      if co_num(tr) then tirar[#tirar + 1] = { co_num(tr), co_num(sz) or 0 } end
    end
    for _, x in ipairs(tirar) do pcall(game.party_remove_prisoners, mp, x[1], x[2]) end
    M[#M + 1] = TR("Derrota para " .. nomeO .. ": voce perdeu " .. nT .. " soldado(s)" ..
                (comps > 0 and (" e " .. comps .. " companheiro(s) se espalharam pelas tavernas") or "") .. ".",
                "Defeated by " .. nomeO .. ": you lost " .. nT .. " soldier(s)" ..
                (comps > 0 and (" and " .. comps .. " companion(s) scattered to the taverns") or "") .. ".",
      nomeO .. " kar\197\159\196\177s\196\177nda yenilgi: " .. nT .. " asker kaybettiniz" ..
                (comps > 0 and (" ve " .. comps .. " yolda\197\159\196\177n\196\177z tavernalara da\196\159\196\177ld\196\177") or "") .. ".")
    -- 2) ouro: -20%
    local _, ouro = pcall(game.store_troop_gold, 0, P)
    local perda = math.floor((co_num(ouro) or 0) * 0.2)
    if perda > 0 then pcall(game.troop_remove_gold, P, perda) end
    -- 3) itens: 3 do inventario e, com 10% de chance, uma peca da armadura
    local perdidos = {}
    local okC, cap = pcall(game.troop_get_inventory_capacity, 0, P)
    local inv = {}
    for i = 10, ((okC and co_num(cap)) or 10) - 1 do
      local _, it = pcall(game.troop_get_inventory_slot, 0, P, i)
      if (co_num(it) or -1) >= 0 then inv[#inv + 1] = { i, co_num(it) } end
    end
    for _ = 1, math.min(3, #inv) do
      local x = table.remove(inv, math.random(1, #inv))
      perdidos[#perdidos + 1] = pvp_item_nome(x[2])
      pcall(game.troop_set_inventory_slot, P, x[1], -1)
    end
    local armadura = nil
    if math.random(1, 100) <= 10 then
      local pecas = {}
      for i = 4, 7 do                                                 -- cabeca, corpo, pes, maos
        local _, it = pcall(game.troop_get_inventory_slot, 0, P, i)
        if (co_num(it) or -1) >= 0 then pecas[#pecas + 1] = { i, co_num(it) } end
      end
      if #pecas > 0 then
        local x = pecas[math.random(1, #pecas)]
        armadura = pvp_item_nome(x[2])
        pcall(game.troop_set_inventory_slot, P, x[1], -1)
      end
    end
    M[#M + 1] = TR("Voce perdeu " .. perda .. " denares" ..
                (#perdidos > 0 and (" e os itens: " .. table.concat(perdidos, ", ")) or "") ..
                (armadura and ("; tambem perdeu a armadura " .. armadura) or "") .. ".",
                "You lost " .. perda .. " denars" ..
                (#perdidos > 0 and (" and the items: " .. table.concat(perdidos, ", ")) or "") ..
                (armadura and ("; you also lost the armor " .. armadura) or "") .. ".",
      perda .. " dinar kaybettiniz" ..
                (#perdidos > 0 and ("; kaybedilen e\197\159yalar: " .. table.concat(perdidos, ", ")) or "") ..
                (armadura and ("; z\196\177rh\196\177n\196\177z\196\177 da kaybettiniz: " .. armadura) or "") .. ".")
    -- 4) preso (33%) ou reaparece longe do vencedor
    if tonumber(R.preso) == 1 then
      CO.preso_iniciar(R, nomeO, data)
      M[#M + 1] = nomeO .. TR(" levou voce como prisioneiro: voce fica preso por 1 dia.", " took you prisoner: you will be held for 1 day.",
      " sizi esir ald\196\177: 1 g\195\188n esir kalacaks\196\177n\196\177z.")
    else
      M[#M + 1] = CO.pvp_reposicionar()
    end
  else
    -- baixas da batalha
    local nm, nf = 0, 0
    for _, x in ipairs(pvp_lista_ler(R["l" .. lado .. "mortos"])) do
      if not heroi(x[1]) then pcall(game.party_remove_members, mp, x[1], x[2]); nm = nm + x[2] end
    end
    for _, x in ipairs(pvp_lista_ler(R["l" .. lado .. "feridos"])) do
      if not heroi(x[1]) then pcall(game.party_wound_members, mp, x[1], x[2]); nf = nf + x[2] end
    end
    if venc == lado then
      M[#M + 1] = TR((fugiu == outro and (nomeO .. " fugiu da batalha. ") or ("Vitoria sobre " .. nomeO .. "! ")) ..
                  "Seus soldados: " .. nm .. " morto(s) e " .. nf .. " ferido(s).",
                  (fugiu == outro and (nomeO .. " fled the battle. ") or ("Victory over " .. nomeO .. "! ")) ..
                  "Your soldiers: " .. nm .. " dead and " .. nf .. " wounded.",
      (fugiu == outro and (nomeO .. " sava\197\159tan ka\195\167t\196\177. ") or (nomeO .. " kar\197\159\196\177s\196\177nda zafer! ")) ..
                  "Askerleriniz: " .. nm .. " \195\182l\195\188, " .. nf .. " yaral\196\177.")
    elseif fugiu == lado then
      M[#M + 1] = TR("Voce fugiu da batalha contra " .. nomeO .. ". Seus soldados: " .. nm .. " morto(s) e " .. nf .. " ferido(s).", "You fled the battle against " .. nomeO .. ". Your soldiers: " .. nm .. " dead and " .. nf .. " wounded.",
      nomeO .. " ile sava\197\159tan ka\195\167t\196\177n\196\177z. Askerleriniz: " .. nm .. " \195\182l\195\188, " .. nf .. " yaral\196\177.")
    else
      M[#M + 1] = TR("A batalha contra " .. nomeO .. " acabou sem vencedor. Seus soldados: " .. nm .. " morto(s) e " .. nf .. " ferido(s).", "The battle against " .. nomeO .. " ended without a winner. Your soldiers: " .. nm .. " dead and " .. nf .. " wounded.",
      nomeO .. " ile sava\197\159 kazanans\196\177z bitti. Askerleriniz: " .. nm .. " \195\182l\195\188, " .. nf .. " yaral\196\177.")
    end
    -- quem fugiu: punicao da fuga
    if fugiu == lado then
      local pct, moral = tonumber(R.fuga_pct) or 0, tonumber(R.fuga_moral) or 0
      local perdas, total = {}, 0
      if pct > 0 then
        local _, ns = pcall(game.party_get_num_companion_stacks, 0, mp)
        for s = 0, (co_num(ns) or 0) - 1 do
          local _, tr = pcall(game.party_stack_get_troop_id, 0, mp, s)
          local _, sz = pcall(game.party_stack_get_size, 0, mp, s)
          tr, sz = co_num(tr), co_num(sz) or 0
          if tr and not heroi(tr) then
            local n = math.floor(sz * pct / 100)
            if n > 0 then perdas[#perdas + 1] = { tr, n } end
          end
        end
        for _, x in ipairs(perdas) do pcall(game.party_remove_members, mp, x[1], x[2]); total = total + x[2] end
      end
      if moral > 0 then
        local okM, mo = pcall(game.party_get_morale, 0, mp)
        if okM and co_num(mo) then pcall(game.party_set_morale, mp, math.max(0, co_num(mo) - moral)) end
      end
      M[#M + 1] = TR((pct > 0) and ("Na fuga voce perdeu " .. total .. " soldado(s) (" .. pct .. "%)" ..
                  (moral > 0 and (" e " .. moral .. " de moral") or "") .. ".") or "Voce fugiu sem perdas.",
                  (pct > 0) and ("While fleeing you lost " .. total .. " soldier(s) (" .. pct .. "%)" ..
                  (moral > 0 and (" and " .. moral .. " morale") or "") .. ".") or "You fled without losses.",
      (pct > 0) and ("Ka\195\167arken " .. total .. " asker kaybettiniz (%" .. pct .. ")" ..
                  (moral > 0 and (" ve " .. moral .. " moral") or "") .. ".") or "Kay\196\177ps\196\177z ka\195\167t\196\177n\196\177z.")
    end
    -- vencedor: experiencia pelos inimigos caidos (como no jogo base) e os feridos do perdedor como prisioneiros
    if venc == lado then
      local caidos = pvp_lista_ler(R["l" .. outro .. "mortos"])
      for _, x in ipairs(pvp_lista_ler(R["l" .. outro .. "feridos"])) do caidos[#caidos + 1] = x end
      local ganho = 0
      for _, x in ipairs(caidos) do
        local okL, nv = pcall(game.store_character_level, 0, x[1])
        nv = (okL and co_num(nv)) or 1
        ganho = ganho + math.floor((nv + 10) * (nv + 10) / 10) * x[2]
      end
      ganho = math.floor(math.min(ganho, 40000) * math.random(50, 100) / 100)
      if ganho > 0 then pcall(game.party_add_xp, mp, ganho) end
      local nP = 0
      if fugiu ~= outro then
        local okP, capP = pcall(game.party_get_free_prisoners_capacity, 0, mp)
        capP = (okP and co_num(capP)) or 0
        for _, x in ipairs(pvp_lista_ler(R["l" .. outro .. "feridos"])) do
          local n = math.min(x[2], capP - nP)
          if n > 0 and not heroi(x[1]) then pcall(game.party_add_prisoners, mp, x[1], n); nP = nP + n end
        end
      end
      M[#M + 1] = TR("Sua party ganhou " .. ganho .. " de experiencia" ..
                  (nP > 0 and (" e " .. nP .. " prisioneiro(s)") or "") .. "." ..
                  ((tonumber(R.preso) == 1) and (" " .. nomeO .. " foi capturado e fica preso com voce por 1 dia.") or ""),
                  "Your party gained " .. ganho .. " experience" ..
                  (nP > 0 and (" and " .. nP .. " prisoner(s)") or "") .. "." ..
                  ((tonumber(R.preso) == 1) and (" " .. nomeO .. " was captured and is held with you for 1 day.") or ""),
      "Birli\196\159iniz " .. ganho .. " deneyim kazand\196\177" ..
                  (nP > 0 and (" ve " .. nP .. " esir ald\196\177") or "") .. "." ..
                  ((tonumber(R.preso) == 1) and (" " .. nomeO .. " esir al\196\177nd\196\177 ve 1 g\195\188n sizinle kalacak.") or ""))
    end
  end
  local txt = table.concat(M, " ")
  pcall(game.display_message, txt, derrotado and 0xFF6666 or 0x66FF66)
  pcall(game.display_log_message, txt, derrotado and 0xFF6666 or 0x66FF66)
  log("batalha: resultado aplicado (lado " .. lado .. ", " .. tostring(R.motivo) .. "): " .. txt)
  -- v116b: quem saqueava e perdeu (ou fugiu) para de saquear; quem venceu continua o saque
  local okSp, errSp = pcall(CO.saque_pos_batalha, derrotado or fugiu == lado)
  if not okSp then log("saque: erro depois da batalha: " .. tostring(errSp)) end
end

-- ---------------------------------------------------------------------------------
-- v116b: SAQUE DE VILA x BATALHA ENTRE JOGADORES. A batalha interrompe o descanso do saque e o gatilho de 1 h do
-- jogo base larga o saque ("atacado durante o saque"), mas a vila continuava "sendo saqueada" por mim nos dois PCs
-- (saque fantasma). Agora: perdeu/fugiu -> o saque para e a vila volta ao normal (o outro PC recebe pelo |vr|);
-- venceu/empate/duelo -> o saque continua de onde estava (menu coop_vila_saquear, como o saque em dupla).
-- ---------------------------------------------------------------------------------
function CO.saque_meu()
  local c = game.const
  if not (c.p_village_1 and c.p_salt_mine) then return nil end
  local sc = CO.script("script_coop_ler_descanso")
  if sc and pcall(game.call_script, sc) then
    local v = co_num(game.reg3)
    if v and v >= c.p_village_1 and v < c.p_salt_mine then return v end
  end
  for v = c.p_village_1, c.p_salt_mine - 1 do
    local st, _, _, _, por = CO.vila_ler(v)
    if st == 1 and por == c.p_main_party then return v end
  end
  return nil
end

-- v117b: CONFERENCIA DOS FEUDOS (a cada 5 s no mapa). No teste Tash Kulun ficou "(Sob cerco)"/sendo saqueada para
-- sempre depois de ajudar o outro PC contra os agricultores. Regras:
--  * saque (vila, estado 1) ou cerco (cidade/castelo, slot 54) feito pelo MEU grupo: so continua se eu estou mesmo
--    saqueando ($g_player_raiding_village) / sitiando ($g_player_besiege_town) esse lugar; senao volta ao normal;
--  * feito pelo grupo do OUTRO JOGADOR: so continua se ele esta mesmo saqueando (|vr| dele) / sitiando (estado cerco:X)
--    esse lugar; senao volta ao normal;
--  * feito por NPC: nao mexe (e o jogo base);
--  * feudo normal (estado 0, sem cerco) que nao e o do aviso atual do outro jogador: texto embaixo do nome apagado
--    (o "(Sob cerco)"/"(lutando contra bandidos)" que o coop pos e nao saiu).
CO.FEUDOS_INTERVALO = 5000
-- v117d: a regra do script_process_sieges do jogo base (module_scripts): o cerco acaba se o sitiante sumiu, esta a mais
-- de 5 do centro ou nao esta mais em guerra com ele, A NAO SER que outro lorde inimigo esteja a menos de 4 (ai ele
-- assume o cerco: slot 54 = a party dele)
function CO.cerco_npc_acabou(centro, sitiante)
  local c = game.const
  local function dist(a, b)
    local ok, d = pcall(game.store_distance_to_party_from_party, 0, a, b)
    return ok and co_num(d) or 1e9
  end
  local function inimigo(p)
    local okC, fc = pcall(game.store_faction_of_party, 0, centro)
    local okP, fp = pcall(game.store_faction_of_party, 0, p)
    if not (okC and okP) then return false end
    local okR, r = pcall(game.store_relation, 0, fp, fc)
    return okR and co_num(r) and co_num(r) < 0
  end
  local okA, ativo = pcall(game.party_is_active, sitiante)
  if okA and ativo == true and dist(centro, sitiante) <= 5 and inimigo(sitiante) then return false end
  local ini, fim = c.trp_npc1, c.trp_knight_1_1_wife
  if not (ini and fim) then return false end                      -- sem a lista de lordes: deixa o jogo base decidir
  for t = ini, fim - 1 do
    local okO, oc = pcall(game.troop_get_slot, 0, t, 2)            -- slot_troop_occupation
    if okO and co_num(oc) == 2 then                                -- slto_kingdom_hero
      local okL, lp = pcall(game.troop_get_slot, 0, t, 10)         -- slot_troop_leaded_party
      lp = okL and co_num(lp) or -1
      if lp >= 0 and lp ~= sitiante then
        local okV, viva = pcall(game.party_is_active, lp)
        if okV and viva == true and dist(centro, lp) < 4 and inimigo(lp) then
          pcall(game.party_set_slot, centro, 54, lp)
          return false
        end
      end
    end
  end
  return true
end
function CO.feudos_conferir(agora)
  if agora - (CO.feudosT or -1e9) < CO.FEUDOS_INTERVALO then return 0 end
  CO.feudosT = agora
  if CO.batalha or CO.dl or CO.espera or CO.vilaDiv then return 0 end    -- batalha/saque em dupla em andamento
  local c = game.const
  local mp = c.p_main_party
  if not (c.p_village_1 and c.p_salt_mine and c.p_town_1) then return 0 end
  local sc = CO.script("script_coop_ler_descanso")
  local sitiando, saqueando = -1, -1
  if sc and pcall(game.call_script, sc) then sitiando, saqueando = co_num(game.reg2) or -1, co_num(game.reg3) or -1 end
  local outroTxt = (CO.conectado and CO.outroTxt) or ""
  local outroCerco = tonumber(outroTxt:match("^cerco:(%d+):[12]$") or "")
  local V = CO.vilaOutro
  local aviso = CO.outro and CO.outro.texto
  local n = 0
  local function s(p, k) local ok, x = pcall(game.party_get_slot, 0, p, k); return ok and co_num(x) or -1 end
  local function nome(p) game.str_store_party_name(5, p); return tostring(game.s5) end
  for p = c.p_town_1, c.p_salt_mine - 1 do
    if CO.eh_vila(p) then
      local st, por = s(p, 35), s(p, 34)
      if st == 1 and por == mp and saqueando ~= p and not (CO.vilaRetomar and CO.vilaRetomar.v == p) then
        local sp = CO.script("script_coop_saque_parar")
        if sp then pcall(game.call_script, sp, p) end
        n = n + 1
        log("feudos: " .. nome(p) .. " estava 'sendo saqueada' por mim, mas eu nao estou saqueando; voltou ao normal")
      elseif st == 1 and ghost and por == ghost and not (V and V.v == p and V.st == 1) then
        CO.vila_aplicar(p, 0, 0, 0, -1, false)
        n = n + 1
        log("feudos: " .. nome(p) .. " estava 'sendo saqueada' pelo outro jogador, mas ele nao esta saqueando; voltou ao normal")
      elseif st == 0 and p ~= aviso then
        pcall(game.party_set_extra_text, p, "")
      end
    else
      local por = s(p, 54)
      local quem = (por == mp and por >= 0) and "eu" or ((ghost and por == ghost) and "o outro jogador") or nil
      if quem and ((quem == "eu" and sitiando ~= p) or (quem ~= "eu" and outroCerco ~= p)) then
        local ls = CO.script("script_lift_siege")
        if not (ls and pcall(game.call_script, ls, p, 0)) then
          pcall(game.party_set_slot, p, 54, -1)
          pcall(game.party_set_extra_text, p, "")
        end
        n = n + 1
        log("feudos: " .. nome(p) .. " estava sitiada por " .. quem .. ", mas o cerco nao existe mais; voltou ao normal")
      elseif por >= 0 and not quem and CO.cerco_npc_acabou(p, por) then
        -- v117d: cerco de NPC: o jogo base so confere 1 vez por DIA de jogo (script_process_sieges, 24 h); no teste
        -- Knudarr ficou "sitiado" muito tempo com o exercito ja longe. Mesma regra do jogo base, na hora
        local ls = CO.script("script_lift_siege")
        if ls then pcall(game.call_script, ls, p, 1) end
        n = n + 1
        log("feudos: o cerco de NPC a " .. nome(p) .. " acabou (sitiante longe/sumiu/em paz, sem outro lorde inimigo perto)")
      elseif por < 0 and s(p, 35) == 0 and p ~= aviso then
        pcall(game.party_set_extra_text, p, "")
      end
    end
  end
  return n
end

function CO.saque_pos_batalha(perdeu)
  local S = CO.saqueAntes
  CO.saqueAntes = nil
  if not S then return end
  local c = game.const
  local st, _, _, _, por = CO.vila_ler(S.v)
  game.str_store_party_name(5, S.v)
  local vila = tostring(game.s5)
  if st ~= 1 or por ~= c.p_main_party then
    log("saque: a vila " .. vila .. " nao esta mais sendo saqueada por mim (estado " .. tostring(st) .. ")")
    return
  end
  local okD, d = pcall(game.store_distance_to_party_from_party, 0, S.v, c.p_main_party)
  local longe = okD and tonumber(d) and tonumber(d) >= 4             -- raid_distance: fui levado para longe
  if perdeu or longe then
    local sc = CO.script("script_coop_saque_parar")
    if sc then pcall(game.call_script, sc, S.v) end
    CO.vilaRetomar = nil
    pcall(game.display_message, TR("Voce parou de saquear " .. vila .. ".", "You stopped looting " .. vila .. ".",
      vila .. " ya\196\159mas\196\177n\196\177 b\196\177rakt\196\177n\196\177z."), 0xFF6666)
    log("saque: parei de saquear " .. vila .. (perdeu and " (perdi a batalha)" or " (longe da vila)"))
    return
  end
  CO.vilaRetomar = { v = S.v, t = getTime() }
  log("saque: venci; o saque de " .. vila .. " continua")
end

-- ---------------------------------------------------------------------------------
-- v83: RESULTADO DA BATALHA CONJUNTA (cada PC aplica o lado dele e o grupo NPC no proprio mundo; a replica nao
-- copia tropas). vencedor e fugiu sao TIMES; lNtime diz o time de cada lado (2 = o NPC).
--  * Quem entrou ajudou o NPC (jogadores em times diferentes): e a batalha entre jogadores de sempre (mesmas regras
--    de derrota, fuga e prisao); as baixas do NPC contam como do outro jogador para a XP e os prisioneiros do
--    vencedor. O NPC volta ao mapa com o que sobrou, fora da party de quem o ajudou.
--  * Os dois juntos contra o NPC: vitoria sem punicao (baixas, XP dividida; os feridos do NPC viram prisioneiros de
--    quem comecou a batalha; o grupo NPC acaba). Derrota: as regras de derrota do PvP e os dois ficam presos com o
--    grupo NPC por 1 dia (seguindo o grupo).
-- ---------------------------------------------------------------------------------
local function conj_juntar(a, b)
  if not a or a == "" then return b or "" end
  if not b or b == "" then return a end
  return a .. "," .. b
end

-- o grupo NPC neste mundo: mortos saem, feridos ficam feridos; se o time dele foi derrotado, o grupo acaba
function CO.conj_npc(R, jogadoresVenceram)
  local npc = tonumber(R.npc or "")
  if not npc or npc < 0 then return end
  local okA, viva = pcall(game.party_is_active, npc)
  if not (okA and viva == true) then return end
  -- v121: o meu grupo nao sai da batalha do encontro aqui (era da v107): o motor a encerra ao fechar o menu, e
  -- encerrar duas vezes estraga a lista de batalhas do mapa (ver COOP_YAMA.sair)
  local tipo = tostring(R.tipo or "grupo")
  local F = CO.faixas()
  local function heroi(tr) return tr >= F.heroiIni and tr <= F.heroiFim end
  if tipo == "bandidos" then
    -- v85: bandidos de uma vila (nao sao um grupo do mapa): vencidos, a vila fica livre deles
    if jogadoresVenceram then
      pcall(game.party_set_slot, npc, 39, 0)          -- slot_village_infested_by_bandits
      log("batalha conjunta: os bandidos de " .. co_nome_party(npc) .. " foram derrotados; a vila esta livre")
    end
    return
  end
  local grupos = CO.conj_grupos(npc)
  -- v129: os grupos que entraram na batalha ao lado dele se soltam quando ela acaba: valem os anotados no comeco (se o
  -- numero ainda e de um grupo do mesmo reino)
  local tem, okFn, fn = {}, pcall(game.store_faction_of_party, 0, npc)
  for _, g in ipairs(grupos) do tem[g] = true end
  for sg in tostring(R.npcgr or ""):gmatch("%d+") do
    local g = tonumber(sg)
    local okG, viv = pcall(game.party_is_active, g)
    if not tem[g] and g ~= game.const.p_main_party and g ~= ghost and not CO.eh_centro(g) and okG and viv == true then
      local okF, fg = pcall(game.store_faction_of_party, 0, g)
      local okR, rl = pcall(game.store_relation, 0, okF and fg or -1, okFn and fn or -1)      -- v132: ou reino amigo dele
      if okF and okFn and (fg == fn or (okR and (co_num(rl) or 0) > 0)) then tem[g] = true; grupos[#grupos + 1] = g end
    end
  end
  if jogadoresVenceram then
    -- v85: castelo/cidade/vila: guarnicao (e os lordes dentro) derrotada; o grupo continua no mapa sem soldados
    -- que possam lutar, e o jogo base faz o resto quando quem atacou voltar (tomar o castelo, saquear a vila).
    -- Grupo do mapa: acaba; os lordes ficam livres (o jogo base os poe num grupo novo depois)
    for _, g in ipairs(grupos) do
      local _, ns = pcall(game.party_get_num_companion_stacks, 0, g)
      local tirar = {}
      for s = 0, (co_num(ns) or 0) - 1 do
        local _, tr = pcall(game.party_stack_get_troop_id, 0, g, s)
        local _, sz = pcall(game.party_stack_get_size, 0, g, s)
        tr, sz = co_num(tr), co_num(sz) or 0
        if tr and sz > 0 then tirar[#tirar + 1] = { tr, sz } end
      end
      for _, x in ipairs(tirar) do
        if heroi(x[1]) then
          pcall(game.troop_set_health, x[1], 5)        -- lorde derrotado: ferido
          if tipo == "grupo" then pcall(game.troop_set_slot, x[1], 10, -1) end   -- slot_troop_leaded_party
        elseif tipo == "centro" then
          pcall(game.party_wound_members, g, x[1], x[2])
        end
      end
      if tipo == "grupo" then pcall(COOP_YAMA.remover, g) end   -- v113; [yama-1] remover_seguro (antes: remove_party direto)
    end
    log("batalha conjunta: " .. tostring(R.l2nome) .. " derrotado (" .. tipo .. ", " .. #grupos .. " grupo(s))")
    return
  end
  -- baixas: cada tropa sai do primeiro grupo que a tem (guarnicao, lordes anexados, exercito)
  local function tirar_de(n, tr, ferir)
    for _, g in ipairs(grupos) do
      if n <= 0 then return end
      local okC, tem = pcall(game.party_count_members_of_type, 0, g, tr)
      tem = (okC and co_num(tem)) or 0
      local k = math.min(n, tem)
      if k > 0 then
        pcall(ferir and game.party_wound_members or game.party_remove_members, g, tr, k)
        n = n - k
      end
    end
  end
  local nm, nf = 0, 0
  for _, x in ipairs(pvp_lista_ler(R.l2mortos)) do
    if not heroi(x[1]) then tirar_de(x[2], x[1], false); nm = nm + x[2] end
  end
  for _, x in ipairs(pvp_lista_ler(R.l2feridos)) do
    if not heroi(x[1]) then tirar_de(x[2], x[1], true); nf = nf + x[2] end
  end
  if tipo ~= "grupo" then
    log("batalha conjunta: " .. tostring(R.l2nome) .. " resistiu: " .. nm .. " morto(s) e " .. nf .. " ferido(s) a menos")
    return
  end
  -- volta a andar: patrulha em volta de onde esta (estava parado desde a batalha)
  local c = game.const
  if pcall(game.party_get_position, 0, npc) and c.ai_bhvr_patrol_location then
    pcall(game.party_set_ai_target_position, npc, game.pos.new({ o = vector3.new({ x = game.pos0.o.x, y = game.pos0.o.y, z = 0 }) }))
    pcall(game.party_set_ai_patrol_radius, npc, 5)
    pcall(game.party_set_ai_behavior, npc, c.ai_bhvr_patrol_location)
  end
  log("batalha conjunta: " .. tostring(R.l2nome) .. " volta ao mapa com " .. nm .. " morto(s) e " .. nf .. " ferido(s) a menos")
end

-- v115: SAQUE da vitoria conjunta (relato: "os dois jogadores ficam sem saque"). Igual ao jogo base
-- (script_party_give_xp_and_gold e script_party_calculate_loot), com a contribuicao de cada jogador = 50%: cada PC
-- da a sua parte de ouro e enche trp_temp_troop com os itens dos inimigos caidos; o menu coop_saque abre a tela de
-- saque do jogo base quando eu estiver no mapa. Devolve ouro, itens
function CO.conj_saque(caidos)
  local c = game.const
  local mp, P = c.p_main_party, c.trp_player
  local T = c.trp_temp_troop or CO.id("ID_troops.py", "trp_temp_troop")
  local function eh_heroi(tr) local ok, h = pcall(game.troop_is_hero, tr); return ok and h == true end
  -- partes da minha party (script_calculate_main_party_shares): 10 + 1 por soldado + 3 por heroi (sem mim)
  local partes = 10
  local _, ns = pcall(game.party_get_num_companion_stacks, 0, mp)
  for s = 1, (co_num(ns) or 0) - 1 do
    local _, tr = pcall(game.party_stack_get_troop_id, 0, mp, s)
    local _, sz = pcall(game.party_stack_get_size, 0, mp, s)
    tr, sz = co_num(tr), co_num(sz) or 0
    if tr then partes = partes + (eh_heroi(tr) and 3 or sz) end
  end
  local base = 0
  for _, x in ipairs(caidos) do
    if not eh_heroi(x[1]) then
      local okL, nv = pcall(game.store_character_level, 0, x[1])
      nv = (okL and co_num(nv)) or 1
      base = base + math.floor((nv + 10) * (nv + 10) / 10) * x[2]
    end
  end
  base = math.min(math.floor(base * 50 / 100), 40000)
  local ouro = math.floor(math.min(base * 10, 60000) * math.random(50, 100) / 100 / partes)
  if ouro > 0 then
    local sc = CO.script("script_troop_add_gold")
    if not (sc and pcall(game.call_script, sc, P, ouro)) then pcall(game.troop_add_gold, P, ouro) end
  end
  local itens = 0
  if T then
    pcall(game.troop_clear_inventory, T)
    local okS, saq = pcall(game.party_get_skill_level, 0, mp, c.skl_looting or 22)
    saq = (okS and co_num(saq)) or 0
    local prob = math.floor(10 * 3 * 50 * (saq + 10) / 10 / partes)
    local n = 0
    for _, x in ipairs(caidos) do
      if not eh_heroi(x[1]) then
        for _ = 1, x[2] do
          n = n + 1
          if n > 400 then break end                     -- batalha enorme: o resto nao muda muito o saque
          pcall(game.troop_loot_troop, T, x[1], prob)
        end
      end
    end
    local okC, cap = pcall(game.troop_get_inventory_capacity, 0, T)
    for i = 0, ((okC and co_num(cap)) or 0) - 1 do
      local okI, it = pcall(game.troop_get_inventory_slot, 0, T, i)
      if okI and (co_num(it) or -1) >= 0 then itens = itens + 1 end
    end
    if itens > 0 then CO.saque = { t = getTime() } end
  end
  log(string.format("batalha conjunta: saque: %d de ouro e %d item(ns) (partes %d)", ouro, itens, partes))
  return ouro, itens
end

-- v115: o menu coop_saque (entrada): reg0 = 1 primeira vez (abrir a tela de saque), 0 = ja vi (voltar ao mapa)
function coop_saque_menu()
  if CO.saque and not CO.saque.visto then
    CO.saque.visto, CO.saque.abriuT = true, getTime()
    game.reg0 = 1
  else
    if CO.saque then log("saque: tela fechada") end
    CO.saque = nil
    game.reg0 = 0
  end
end

-- v115: no mapa livre (sem batalha, encontro ou menu), abre o saque que ficou pendente
-- (OnWorldTrigger: so roda com o mapa aberto, fora de menus e telas)
CO.SAQUE_ESPERA = 300             -- ms no mapa antes de abrir a tela de saque (era 2500)
function CO.saque_tick(agora)
  -- v135: fuga da prisao vencida em dupla: o menu do jogo base solta o lorde (conversa de agradecimento)
  local W = CO.fugaMenu
  if W and agora - W.t > CO.SAQUE_ESPERA and not (CO.batalha or CO.meuEstado or CO.atacado or CO.espera or CO.convitePend or CO.saque) then
    CO.fugaMenu = nil
    local m = CO.menu("menu_sneak_into_town_caught_ran_away")
    if m then
      CO.meuEstado, CO.meuEstadoT = "dialogo:-1", agora
      pcall(CO.estado_enviar)
      log("tarefa: abrindo o fim da fuga da prisao")
      pcall(game.jump_to_menu, m)
      return
    end
  end
  local S = CO.saque
  if S and S.visto and agora - (S.abriuT or 0) > 1000 then
    -- voltei ao mapa com a tela ainda marcada como aberta (o menu nao entrou de novo): acabou
    log("saque: tela fechada (voltei ao mapa)")
    CO.saque, S = nil, nil
  end
  if not S then
    -- v115: convite (duelo/ataque) que chegou com a tela de saque aberta: abre agora, no mapa
    local P = CO.convitePend
    if P and not CO.batalha and not CO.meuEstado then
      CO.convitePend = nil
      log("saque: abrindo o convite de " .. tostring(P.tipo) .. " que chegou durante a tela de saque")
      CO.convite_abrir(P.tipo, P.nome, P.dados)
    end
    return
  end
  if S.visto or CO.batalha or CO.meuEstado or CO.atacado or CO.espera or CO.convitePend then return end
  -- ele esta falando comigo. v119: "dialogo:-1" e uma tela coop dele (saque, decisao): nao espera (as duas telas de
  -- saque da batalha conjunta abrem juntas; antes a segunda esperava a primeira fechar)
  if CO.outro and (CO.outro.restrito or CO.outro.tipo == "dialogo") and CO.outro.a ~= -1 then return end
  -- v120g (teste 20/12): esperava 2,5 s no mapa e os jogadores andavam antes da tela abrir; agora abre logo
  if agora - S.t < CO.SAQUE_ESPERA or agora - (S.tent or -1e9) < 3000 then return end
  S.tent = agora
  if agora - S.t > 120000 then CO.saque = nil; log("saque: nao deu para abrir a tela em 2 min"); return end
  local m = CO.menu("menu_coop_saque")
  if not m then return end
  -- ocupado enquanto a tela esta aberta: o outro jogador nao consegue me abordar nem desafiar
  CO.meuEstado, CO.meuEstadoT = "dialogo:-1", agora
  pcall(CO.estado_enviar)
  log("saque: abrindo a tela de saque")
  pcall(game.jump_to_menu, m)
end

-- v115: abre a tela de convite de duelo / de ataque do outro jogador
function CO.convite_abrir(tipo, nome, dados)
  game.s10 = nome
  if tipo == "vas" then CO.vas_abrir(nome, dados); return end   -- v122
  if tipo == "duelo" then
    CO.atacado = { tipo = "duelo" }                   -- v81: a vigia fecha a tela se ele cancelar
    local m = CO.menu("menu_coop_convite_duelo")
    if m then pcall(game.jump_to_menu, m) end
  else
    CO.atacado = { tipo = "ataque" }
    CO.batalhaTam = 150
    local m = CO.menu("menu_coop_tamanho")            -- v81: primeiro eu escolho o tamanho, depois lutar/fugir
    if m then pcall(game.jump_to_menu, m) end
  end
end

-- v129: baixas dos aliados (guarnicao da cidade defendida, lordes ao lado), iguais nos dois PCs
function CO.conj_aliados(R)
  local G = {}
  for sg in tostring(R.algr or ""):gmatch("%d+") do
    local okA, viva = pcall(game.party_is_active, tonumber(sg))
    if okA and viva == true and tonumber(sg) ~= game.const.p_main_party then G[#G + 1] = tonumber(sg) end
  end
  if #G == 0 then return end
  local F, n = CO.faixas(), { 0, 0 }
  for i, lista in ipairs({ tostring(R.almortos or ""), tostring(R.alferidos or "") }) do
    for str, ssz in lista:gmatch("(%d+)%.(%d+)") do
      local tr, falta = tonumber(str), tonumber(ssz)
      if not (tr >= F.heroiIni and tr <= F.heroiFim) then
        for _, g in ipairs(G) do
          local okC, tem = pcall(game.party_count_members_of_type, 0, g, tr)
          local k = math.min(falta, (okC and co_num(tem)) or 0)
          if k > 0 then
            pcall((i == 2) and game.party_wound_members or game.party_remove_members, g, tr, k)
            falta, n[i] = falta - k, n[i] + k
          end
        end
      end
    end
  end
  log("batalha conjunta: aliados (" .. #G .. " grupo(s)): " .. n[1] .. " morto(s) e " .. n[2] .. " ferido(s)")
end

-- v135: fim de uma tarefa em dupla, nos dois PCs. venceu/perdeu/fugiu: os tres falsos = acabou sem vencedor (queda da
-- conexao): nada muda no mundo e da para tentar de novo
function CO.tarefa_aplicar(R, lado, data, venceu, perdeu, fugiu)
  local mp, P, F = game.const.p_main_party, game.const.trp_player, CO.faixas()
  local tipo, lugar = tostring(R.tipo), tonumber(R.npc or "") or -1
  local comecei = tostring(R.ini) == tostring(lado)
  local outro = 1 - lado
  local nomeO = R["l" .. outro .. "nome"]
  if not nomeO or nomeO == "" then nomeO = co_nomeJ() end
  local function heroi(tr) return tr == P or (tr >= F.heroiIni and tr <= F.heroiFim) end
  local nm, nf = 0, 0
  for _, x in ipairs(pvp_lista_ler(R["l" .. lado .. "mortos"])) do
    if not heroi(x[1]) then pcall(game.party_remove_members, mp, x[1], x[2]); nm = nm + x[2] end
  end
  for _, x in ipairs(pvp_lista_ler(R["l" .. lado .. "feridos"])) do
    if not heroi(x[1]) then pcall(game.party_wound_members, mp, x[1], x[2]); nf = nf + x[2] end
  end
  local caidos, nCaidos = pvp_lista_ler(R.l2mortos), 0
  for _, x in ipairs(pvp_lista_ler(R.l2feridos)) do caidos[#caidos + 1] = x end
  for _, x in ipairs(caidos) do nCaidos = nCaidos + x[2] end
  local M, cor = {}, venceu and 0x66FF66 or 0xFFAA33
  local acabou = venceu or perdeu or fugiu
  local sc = CO.script("script_coop_tarefa_fim")
  if tipo == "fuga" then
    -- os guardas que cairam saem da guarnicao (script_deduct_casualties_from_garrison)
    local falta = 0
    for _, x in ipairs(caidos) do
      local okC, tem = pcall(game.party_count_members_of_type, 0, lugar, x[1])
      local k = math.min(x[2], (okC and co_num(tem)) or 0)
      if k > 0 then pcall(game.party_remove_members, lugar, x[1], k) end
      falta = falta + x[2] - k
    end
    if falta > 0 and CO.grupo_existe(lugar) then
      local okN, ns = pcall(game.party_get_num_companion_stacks, 0, lugar)
      local tirar = {}
      for s = 0, ((okN and co_num(ns)) or 0) - 1 do
        local _, tr = pcall(game.party_stack_get_troop_id, 0, lugar, s)
        local _, sz = pcall(game.party_stack_get_size, 0, lugar, s)
        tr, sz = co_num(tr), co_num(sz) or 0
        if tr and not heroi(tr) and falta > 0 then
          local k = math.min(falta, sz)
          tirar[#tirar + 1] = { tr, k }
          falta = falta - k
        end
      end
      for _, x in ipairs(tirar) do pcall(game.party_remove_members, lugar, x[1], x[2]) end
    end
    if comecei then
      -- o lorde: escapou (4) ou caiu na fuga e ficou para tras (5); o menu do jogo base faz o resto (conversa e soltura)
      local caiu = {}
      for _, lst in ipairs({ R.almortos, R.alferidos }) do
        for _, x in ipairs(pvp_lista_ler(lst)) do caiu[x[1]] = true end
      end
      for _, l in ipairs(CO.fuga_lordes()) do
        local _, v = pcall(game.troop_get_slot, 0, l, 149)
        pcall(game.troop_set_slot, l, 149, (venceu and (co_num(v) or 0) >= 2) and (caiu[l] and 5 or 4) or 0)
      end
      if venceu then CO.fugaMenu = { t = getTime() } end
    end
  elseif acabou then
    if sc then
      local ok, e = pcall(game.call_script, sc, CO.TAREFA[tipo][1], lugar, venceu and 1 or 0, comecei and -1 or nCaidos)
      if not ok then log("tarefa: erro no script do fim: " .. tostring(e)) end
    else log("tarefa: falta script_coop_tarefa_fim (modulo antigo)") end
    -- no jogo base o covil some depois do ataque, vencendo ou nao
    if tipo == "covil" and CO.grupo_existe(lugar) then pcall(COOP_YAMA.remover, lugar) end
  end
  if venceu then
    local ganho = 0
    for _, x in ipairs(caidos) do
      local okL, nv = pcall(game.store_character_level, 0, x[1])
      nv = (okL and co_num(nv)) or 1
      ganho = ganho + math.floor((nv + 10) * (nv + 10) / 10) * x[2]
    end
    ganho = math.floor(math.min(ganho, 40000) * math.random(50, 100) / 100 / 2)
    if ganho > 0 then pcall(game.party_add_xp, mp, ganho) end
    if tipo == "covil" then
      M[#M + 1] = TR("Voce e " .. nomeO .. " destruiram o covil dos bandidos!", "You and " .. nomeO .. " destroyed the bandit hideout!",
        nomeO .. " ile haydut inini yok ettiniz!")
      local okQ, ouro, itens = pcall(CO.conj_saque, caidos)
      if not okQ then log("tarefa: erro no saque: " .. tostring(ouro)); ouro, itens = 0, 0 end
      if ouro > 0 or itens > 0 then
        M[#M + 1] = TR("Sua parte do saque: " .. ouro .. " denares" .. (itens > 0 and (" e " .. itens .. " item(ns)") or "") .. ".",
                       "Your share of the loot: " .. ouro .. " denars" .. (itens > 0 and (" and " .. itens .. " item(s)") or "") .. ".",
                       "Ganimetten pay\196\177n\196\177z: " .. ouro .. " dinar" .. (itens > 0 and (" ve " .. itens .. " e\197\159ya") or "") .. ".")
      end
    elseif tipo == "emboscada" then
      M[#M + 1] = TR("Voce e " .. nomeO .. " derrotaram os bandidos! Na bolsa deles havia algum dinheiro.",
        "You and " .. nomeO .. " defeated the bandits! You found some money in their purses.",
        nomeO .. " ile haydutlar\196\177 yendiniz! Keselerinde biraz para buldunuz.")
    else
      M[#M + 1] = TR("Voce e " .. nomeO .. " passaram pelos guardas e fugiram da cidade!", "You and " .. nomeO .. " got past the guards and escaped!",
        nomeO .. " ile muhaf\196\177zlar\196\177 a\197\159\196\177p ka\195\167t\196\177n\196\177z!")
    end
  elseif perdeu and tipo == "fuga" then
    -- como no jogo base: preso no lugar, mas o exercito (que esperava fora) nao se perde
    local R2 = {}
    for k, v in pairs(R) do R2[k] = v end
    R2.captor_id = tostring(lugar)
    CO.preso_iniciar(R2, co_nome_party(lugar), data)
    cor = 0xFF6666
    M[#M + 1] = TR("Os guardas venceram: voce foi preso em " .. co_nome_party(lugar) .. " por 1 dia.",
      "The guards won: you are held prisoner in " .. co_nome_party(lugar) .. " for 1 day.",
      "Muhaf\196\177zlar kazand\196\177: " .. co_nome_party(lugar) .. " i\195\167inde 1 g\195\188n esir tutulacaks\196\177n\196\177z.")
  elseif perdeu then
    cor = 0xFF6666
    M[#M + 1] = (tipo == "covil") and TR("Os bandidos venceram e abandonaram o covil.", "The bandits won and abandoned the hideout.",
        "Haydutlar kazand\196\177 ve ini terk etti.")
      or TR("Os bandidos derrubaram voces e levaram parte do seu dinheiro.", "The bandits beat you down and took some of your money.",
        "Haydutlar sizi yere serdi ve paran\196\177z\196\177n bir k\196\177sm\196\177n\196\177 ald\196\177.")
  elseif fugiu then
    M[#M + 1] = (tipo == "covil") and TR("Voces recuaram; os bandidos abandonaram o covil.", "You retreated; the bandits abandoned the hideout.",
        "Geri \195\167ekildiniz; haydutlar ini terk etti.")
      or (tipo == "emboscada") and TR("Voces fugiram dos bandidos e perderam parte do dinheiro.", "You ran from the bandits and lost some money.",
        "Haydutlardan ka\195\167t\196\177n\196\177z ve biraz para kaybettiniz.")
      or TR("Voces escaparam, mas quem estava preso ficou para tras.", "You escaped, but the prisoner was left behind.",
        "Ka\195\167t\196\177n\196\177z, ama esir geride kald\196\177.")
  else
    M[#M + 1] = TR("A luta acabou sem vencedor. Da para tentar de novo.", "The fight ended without a winner. You can try again.",
      "Sava\197\159 kazanans\196\177z bitti. Tekrar deneyebilirsiniz.")
  end
  if nm + nf > 0 then
    M[#M + 1] = TR("Seus soldados: " .. nm .. " morto(s) e " .. nf .. " ferido(s).", "Your soldiers: " .. nm .. " dead and " .. nf .. " wounded.",
      "Askerleriniz: " .. nm .. " \195\182l\195\188, " .. nf .. " yaral\196\177.")
  end
  local txt = table.concat(M, " ")
  pcall(game.display_message, txt, cor)
  pcall(game.display_log_message, txt, cor)
  log("tarefa em dupla (" .. tipo .. " em " .. lugar .. "): resultado aplicado (lado " .. lado .. ", " .. tostring(R.motivo) .. "): " .. txt)
end

function CO.conj_aplicar(R, lado, data)
  local okAl, errAl = pcall(CO.conj_aliados, R)              -- v129
  if not okAl then log("batalha conjunta: erro nas baixas dos aliados: " .. tostring(errAl)) end
  local c = game.const
  local mp, P, Fx = c.p_main_party, c.trp_player, CO.faixas()
  local outro = 1 - lado
  local tm, to, tn = tonumber(R["l" .. lado .. "time"]) or 0, tonumber(R["l" .. outro .. "time"]) or 0, tonumber(R.l2time) or 1
  local venc, fug = tonumber(R.vencedor) or -1, tonumber(R.fugiu or "")
  local nomeN = (R.l2nome and R.l2nome ~= "") and R.l2nome or TR("o inimigo", "the enemy", "d\195\188\197\159man")
  local nomeO = (R["l" .. outro .. "nome"] and R["l" .. outro .. "nome"] ~= "") and R["l" .. outro .. "nome"] or co_nomeJ()
  local function copia() local T = {} for k, v in pairs(R) do T[k] = v end; T.conj = nil; T.duelo = "0"; return T end
  local function lado_do_time(t) if t == tm then return lado elseif t == to then return outro end return nil end
  if tm ~= to then
    -- o outro jogador lutou do lado do NPC: batalha entre jogadores, com as regras de sempre. O NPC acaba se o time
    -- dele perdeu o exercito inteiro; senao volta ao mapa com o que sobrou
    CO.conj_npc(R, venc >= 0 and venc ~= tn and R.motivo == "exercito")
    local R2 = copia()
    R2.vencedor = tostring(lado_do_time(venc) or -1)
    R2.fugiu = fug and lado_do_time(fug) and tostring(lado_do_time(fug)) or nil
    if tn ~= tm then                                   -- o NPC era meu inimigo: as baixas dele contam como do outro
      R2["l" .. outro .. "mortos"] = conj_juntar(R["l" .. outro .. "mortos"], R.l2mortos)
      R2["l" .. outro .. "feridos"] = conj_juntar(R["l" .. outro .. "feridos"], R.l2feridos)
    end
    return CO.pvp_aplicar(R2, lado, data)
  end
  -- os dois juntos contra o NPC
  local perdemos = (venc == tn) and (R.motivo == "exercito" or R.motivo == "saiu")
  local vencemos = (venc == tm) and fug ~= tm
  if CO.TAREFA[tostring(R.tipo)] then                                       -- v135
    return CO.tarefa_aplicar(R, lado, data, vencemos and fug ~= tn and R.motivo == "exercito", perdemos, fug == tm)
  end
  CO.conj_npc(R, vencemos and fug ~= tn and R.motivo == "exercito")
  local function heroi(tr) return tr == P or (tr >= Fx.heroiIni and tr <= Fx.heroiFim) end
  if tostring(R["l" .. lado .. "saiu"]) == "1" then
    -- v85: sai do servidor no meio da batalha: os meus soldados recuaram comigo. Baixas ate ali e a punicao da fuga
    -- de quem caiu (33%); o resultado da batalha (vitoria ou derrota do outro) nao vale para mim
    local nm, nf, total = 0, 0, 0
    for _, x in ipairs(pvp_lista_ler(R["l" .. lado .. "mortos"])) do
      if not heroi(x[1]) then pcall(game.party_remove_members, mp, x[1], x[2]); nm = nm + x[2] end
    end
    for _, x in ipairs(pvp_lista_ler(R["l" .. lado .. "feridos"])) do
      if not heroi(x[1]) then pcall(game.party_wound_members, mp, x[1], x[2]); nf = nf + x[2] end
    end
    local perdas = {}
    local _, ns = pcall(game.party_get_num_companion_stacks, 0, mp)
    for s = 0, (co_num(ns) or 0) - 1 do
      local _, tr = pcall(game.party_stack_get_troop_id, 0, mp, s)
      local _, sz = pcall(game.party_stack_get_size, 0, mp, s)
      tr, sz = co_num(tr), co_num(sz) or 0
      if tr and not heroi(tr) and math.floor(sz * 33 / 100) > 0 then perdas[#perdas + 1] = { tr, math.floor(sz * 33 / 100) } end
    end
    for _, x in ipairs(perdas) do pcall(game.party_remove_members, mp, x[1], x[2]); total = total + x[2] end
    local txt = TR("Voce saiu da batalha contra " .. nomeN .. " no meio dela. Seus soldados: " .. nm .. " morto(s) e " ..
                nf .. " ferido(s); na retirada voce perdeu " .. total .. " soldado(s) (33%).",
                "You left the battle against " .. nomeN .. " midway. Your soldiers: " .. nm .. " dead and " ..
                nf .. " wounded; while retreating you lost " .. total .. " soldier(s) (33%).",
      nomeN .. " ile sava\197\159\196\177n ortas\196\177nda ayr\196\177ld\196\177n\196\177z. Askerleriniz: " .. nm .. " \195\182l\195\188, " ..
                nf .. " yaral\196\177; geri \195\167ekilirken " .. total .. " asker kaybettiniz (%33).")
    pcall(game.display_message, txt, 0xFF6666)
    pcall(game.display_log_message, txt, 0xFF6666)
    log("batalha conjunta: resultado aplicado (lado " .. lado .. ", saiu): " .. txt)
    return
  end
  if perdemos then
    local R2 = copia()
    R2.vencedor = tostring(outro)                     -- pvp_aplicar: derrota "para o outro" = para o NPC
    R2["l" .. outro .. "nome"] = nomeN
    R2.preso, R2.captor_id = "1", tostring(R.npc or "")
    return CO.pvp_aplicar(R2, lado, data)
  end
  local M = {}
  local nm, nf = 0, 0
  for _, x in ipairs(pvp_lista_ler(R["l" .. lado .. "mortos"])) do
    if not heroi(x[1]) then pcall(game.party_remove_members, mp, x[1], x[2]); nm = nm + x[2] end
  end
  for _, x in ipairs(pvp_lista_ler(R["l" .. lado .. "feridos"])) do
    if not heroi(x[1]) then pcall(game.party_wound_members, mp, x[1], x[2]); nf = nf + x[2] end
  end
  if vencemos then
    -- XP pelos inimigos caidos (como no jogo base), dividida entre os dois jogadores
    local caidos = pvp_lista_ler(R.l2mortos)
    for _, x in ipairs(pvp_lista_ler(R.l2feridos)) do caidos[#caidos + 1] = x end
    local ganho = 0
    for _, x in ipairs(caidos) do
      local okL, nv = pcall(game.store_character_level, 0, x[1])
      nv = (okL and co_num(nv)) or 1
      ganho = ganho + math.floor((nv + 10) * (nv + 10) / 10) * x[2]
    end
    ganho = math.floor(math.min(ganho, 40000) * math.random(50, 100) / 100 / 2)
    if ganho > 0 then pcall(game.party_add_xp, mp, ganho) end
    local okQ, ouro, nItens = pcall(CO.conj_saque, caidos)      -- v115: ouro e itens para cada um dos dois
    if not okQ then log("batalha conjunta: erro no saque: " .. tostring(ouro)); ouro, nItens = 0, 0 end
    local nP = 0
    -- os feridos do NPC ficam com quem comecou a batalha (num castelo/vila quem cuida disso e o jogo base, ao voltar)
    if tostring(R.ini) == tostring(lado) and tostring(R.tipo or "grupo") == "grupo" then
      local okP, capP = pcall(game.party_get_free_prisoners_capacity, 0, mp)
      capP = (okP and co_num(capP)) or 0
      for _, x in ipairs(pvp_lista_ler(R.l2feridos)) do
        local n = math.min(x[2], capP - nP)
        if n > 0 and not heroi(x[1]) then pcall(game.party_add_prisoners, mp, x[1], n); nP = nP + n end
      end
    end
    M[#M + 1] = TR("Vitoria sobre " .. nomeN .. " ao lado de " .. nomeO .. "! Seus soldados: " .. nm .. " morto(s) e " ..
                nf .. " ferido(s). Sua party ganhou " .. ganho .. " de experiencia" ..
                (nP > 0 and (" e " .. nP .. " prisioneiro(s)") or "") .. ".",
                "Victory over " .. nomeN .. " alongside " .. nomeO .. "! Your soldiers: " .. nm .. " dead and " ..
                nf .. " wounded. Your party gained " .. ganho .. " experience" ..
                (nP > 0 and (" and " .. nP .. " prisoner(s)") or "") .. ".",
      nomeO .. " ile birlikte " .. nomeN .. " kar\197\159\196\177s\196\177nda zafer! Askerleriniz: " .. nm .. " \195\182l\195\188, " ..
                nf .. " yaral\196\177. Birli\196\159iniz " .. ganho .. " deneyim kazand\196\177" ..
                (nP > 0 and (" ve " .. nP .. " esir ald\196\177") or "") .. ".")
    if ouro > 0 or nItens > 0 then                     -- v115
      M[#M + 1] = TR("Sua parte do saque: " .. ouro .. " denares" .. (nItens > 0 and (" e " .. nItens .. " item(ns)") or "") .. ".",
                     "Your share of the loot: " .. ouro .. " denars" .. (nItens > 0 and (" and " .. nItens .. " item(s)") or "") .. ".",
                     "Ganimetten pay\196\177n\196\177z: " .. ouro .. " dinar" .. (nItens > 0 and (" ve " .. nItens .. " e\197\159ya") or "") .. ".")
    end
    local npcV = tonumber(R.npc or "")
    -- v116c: so quando os inimigos eram os AGRICULTORES da vila (saque). Bandidos atacando/ocupando uma vila: nao
    local agric = false
    local cT = game.const
    for _, lst in ipairs({ R.l2mortos, R.l2feridos }) do
      for _, x in ipairs(pvp_lista_ler(lst)) do
        if x[1] == cT.trp_farmer or x[1] == cT.trp_peasant_woman then agric = true end
      end
    end
    if #pvp_lista_ler(R.l2mortos) + #pvp_lista_ler(R.l2feridos) == 0 then agric = true end   -- fugiram todos
    if tostring(R.tipo) == "centro" and CO.eh_vila(npcV) and not agric then
      log("batalha conjunta: vila " .. tostring(npcV) .. " sem agricultores entre os inimigos: nao e saque, sem divisao")
    end
    -- v119: tambem a vitoria contra o LORDE (ou qualquer grupo) que atacou quem estava saqueando uma vila
    local vilaLorde = (tostring(R.tipo) == "grupo") and not CO.vilaDiv and CO.vila_do_saque(tostring(R.ini) == tostring(lado))
    if tostring(R.tipo) == "centro" and CO.eh_vila(npcV) and agric or vilaLorde then
      -- v116: saque de vila: quem comecou decide se divide o saque com quem ajudou
      CO.vilaDiv = { v = vilaLorde or npcV, papel = (tostring(R.ini) == tostring(lado)) and "saqueador" or "ajudante", t = getTime(), fase = "decidir" }
      log("saque em dupla: vitoria em " .. tostring(R.l2nome) .. (vilaLorde and (" (durante o saque da vila " .. vilaLorde .. ")") or "") ..
          "; eu sou o " .. CO.vilaDiv.papel)
    elseif tostring(R.tipo) == "centro" and tostring(R.ini) == tostring(lado) then
      M[#M + 1] = TR("Os defensores de " .. nomeN .. " cairam: volte la para terminar (tomar o castelo ou saquear a vila).", "The defenders of " .. nomeN .. " have fallen: go back there to finish (take the castle or loot the village).",
      nomeN .. " savunucular\196\177 d\195\188\197\159t\195\188: i\197\159i bitirmek i\195\167in oraya d\195\182n\195\188n (kaleyi al\196\177n veya k\195\182y\195\188 ya\196\159malay\196\177n).")
    end
  elseif fug == tm then
    local pct, moral = tonumber(R.fuga_pct) or 0, tonumber(R.fuga_moral) or 0
    local perdas, total = {}, 0
    if pct > 0 then
      local _, ns = pcall(game.party_get_num_companion_stacks, 0, mp)
      for s = 0, (co_num(ns) or 0) - 1 do
        local _, tr = pcall(game.party_stack_get_troop_id, 0, mp, s)
        local _, sz = pcall(game.party_stack_get_size, 0, mp, s)
        tr, sz = co_num(tr), co_num(sz) or 0
        if tr and not heroi(tr) then
          local n = math.floor(sz * pct / 100)
          if n > 0 then perdas[#perdas + 1] = { tr, n } end
        end
      end
      for _, x in ipairs(perdas) do pcall(game.party_remove_members, mp, x[1], x[2]); total = total + x[2] end
    end
    if moral > 0 then
      local okM, mo = pcall(game.party_get_morale, 0, mp)
      if okM and co_num(mo) then pcall(game.party_set_morale, mp, math.max(0, co_num(mo) - moral)) end
    end
    M[#M + 1] = TR("Voces recuaram da batalha contra " .. nomeN .. ". Seus soldados: " .. nm .. " morto(s) e " .. nf ..
                " ferido(s)" .. ((pct > 0) and ("; na fuga voce perdeu " .. total .. " soldado(s) (" .. pct .. "%)") or "") .. ".",
                "You retreated from the battle against " .. nomeN .. ". Your soldiers: " .. nm .. " dead and " .. nf ..
                " wounded" .. ((pct > 0) and ("; while fleeing you lost " .. total .. " soldier(s) (" .. pct .. "%)") or "") .. ".",
      nomeN .. " ile sava\197\159tan geri \195\167ekildiniz. Askerleriniz: " .. nm .. " \195\182l\195\188, " .. nf ..
                " yaral\196\177" .. ((pct > 0) and ("; ka\195\167arken " .. total .. " asker kaybettiniz (%" .. pct .. ")") or "") .. ".")
  else
    M[#M + 1] = TR("A batalha contra " .. nomeN .. " acabou sem vencedor. Seus soldados: " .. nm .. " morto(s) e " .. nf .. " ferido(s).", "The battle against " .. nomeN .. " ended without a winner. Your soldiers: " .. nm .. " dead and " .. nf .. " wounded.",
      nomeN .. " ile sava\197\159 kazanans\196\177z bitti. Askerleriniz: " .. nm .. " \195\182l\195\188, " .. nf .. " yaral\196\177.")
  end
  local txt = table.concat(M, " ")
  pcall(game.display_message, txt, 0x66FF66)
  pcall(game.display_log_message, txt, 0x66FF66)
  log("batalha conjunta: resultado aplicado (lado " .. lado .. ", " .. tostring(R.motivo) .. "): " .. txt)
end

-- ---------- prisao (no PC de quem perdeu) ----------
function CO.preso_gravar()
  local P = CO.preso
  if not P then escrever(CO.PVP_PRESO, ""); return end
  escrever(CO.PVP_PRESO, "id=" .. P.id .. "\r\nmundo=" .. tostring(P.mundo) .. "\r\ncaptor=" .. CO.limpo(P.captor) ..
           (P.captorId and ("\r\ncaptorId=" .. P.captorId) or "") ..        -- v83: preso por um grupo NPC
           "\r\nateMeu=" .. string.format("%.3f", P.ateMeu) ..
           (P.ateOutro and ("\r\nateOutro=" .. string.format("%.3f", P.ateOutro)) or "") .. "\r\n")
end

function CO.preso_iniciar(R, captor, data)
  CO.preso = { id = R.id, mundo = R.mundo, captor = captor, ateMeu = (tonumber(data) or 0) + 24,
               captorId = tonumber(R.captor_id or "") }   -- v83: grupo NPC que me prendeu (nil = o outro jogador)
  CO.preso_gravar()
  log("batalha: fui capturado por " .. tostring(captor) .. " (solto quando o relogio dele ou o meu passar 24 h)")
end

-- prisao que ja estava em andamento neste mundo (o jogo foi fechado no meio)
function CO.preso_carregar(mundo, data)
  local t = ler_pares(CO.PVP_PRESO)
  if not t.id or t.id == "" or tostring(t.mundo) ~= tostring(mundo) then return end
  CO.preso = { id = t.id, mundo = t.mundo, captor = t.captor or TR("o outro jogador", "the other player", "di\196\159er oyuncu"),
               ateMeu = tonumber(t.ateMeu) or 0, ateOutro = tonumber(t.ateOutro or ""),
               captorId = tonumber(t.captorId or "") }
  -- v135: o mundo novo pode estar com outra hora (a do save do outro jogador): nunca faltam mais que 24 h
  if tonumber(data) then CO.preso.ateMeu = math.min(CO.preso.ateMeu, data + 24) end
  CO.preso.confere = true
  log("batalha: continuo prisioneiro de " .. tostring(CO.preso.captor))
end

function CO.preso_soltar(libertado)
  local P = CO.preso
  CO.preso = nil
  CO.preso_gravar()
  CO.meuEstado = nil
  -- v119d: acampado esperando a soltura: para de acampar sozinho (o gatilho do jogo base mostra "Breaking camp...")
  pcall(game.rest_for_hours, 0, 0, 0)
  local onde
  local wx, wy = pvp_pos_vencedor()
  if P and P.captorId then                             -- v83: preso por um grupo NPC: perto de onde ele esta
    local cx, cy = pvp_pos(P.captorId)
    if cx then wx, wy = cx, cy end
  end
  local centro = wx and (CO.pvp_feudo_perto(wx, wy) or CO.pvp_cidade_amiga_perto(wx, wy))
  if centro then
    pcall(game.party_relocate_near_party, game.const.p_main_party, centro, 1)
    onde = pvp_nome_party(centro)
  end
  local msg = TR("Depois de um dia preso, voce escapou de " .. tostring(P and P.captor or "seu captor") ..
              (onde and (" e chegou a " .. onde) or "") .. ".",
              "After a day in captivity, you escaped from " .. tostring(P and P.captor or "your captor") ..
              (onde and (" and reached " .. onde) or "") .. ".",
      "Bir g\195\188n esir kald\196\177ktan sonra ka\195\167t\196\177n\196\177z (" .. tostring(P and P.captor or "sizi esir alan") .. ")" ..
              (onde and (" ve \197\159uraya vard\196\177n\196\177z: " .. onde) or "") .. ".")
  if libertado then                                    -- v108: o outro jogador me libertou antes do fim do dia
    msg = TR(tostring(P and P.captor or "Seu captor") .. " libertou voce" .. (onde and (". Voce chegou a " .. onde) or "") .. ".",
             tostring(P and P.captor or "Your captor") .. " set you free" .. (onde and (". You reached " .. onde) or "") .. ".",
      tostring(P and P.captor or "Sizi esir alan") .. " sizi serbest b\196\177rakt\196\177" .. (onde and (". Vard\196\177\196\159\196\177n\196\177z yer: " .. onde) or "") .. ".")
  end
  pcall(game.display_message, msg, 0xFFAA33)
  pcall(game.display_log_message, msg, 0xFFAA33)
  log("batalha: " .. msg)
  CO.ev_enviar("preso_fim", "")
end

-- a cada tick do mapa enquanto preso: junto do vencedor, parado, ninguem me ataca
function CO.preso_tick(agora, data)
  local P = CO.preso
  if not P then return end
  local c = game.const
  local mp = c.p_main_party
  local fresco = CO.peerData and CO.peerDataT and (agora - CO.peerDataT) < 3000
  if P.confere and fresco then
    P.confere = nil
    if P.ateOutro then P.ateOutro = math.min(P.ateOutro, CO.peerData + 24) end
  end
  if not P.ateOutro and fresco and ghost and fantasma_vivo() then
    P.ateOutro = CO.peerData + 24
    CO.preso_gravar()
  end
  if (tonumber(data) or 0) >= P.ateMeu or (P.ateOutro and fresco and CO.peerData >= P.ateOutro) then
    CO.preso_soltar()
    return
  end
  local okC, cv = false, false
  if P.captorId then okC, cv = pcall(game.party_is_active, P.captorId) end
  if okC and cv == true then
    local x, y = pvp_pos(P.captorId)                   -- v83: preso por um grupo NPC: vou junto com ele
    if x then pvp_ir(mp, x, y) end
  elseif ghost and fantasma_vivo() and not P.captorId then
    local x, y = pvp_pos(ghost)
    if x then pvp_ir(mp, x, y) end
  end
  pcall(game.party_set_ai_behavior, mp, c.ai_bhvr_hold or 0)
  pcall(game.party_set_ai_object, mp, -1)
  -- v119d (pedido): preso pelo outro jogador da para ACAMPAR (Acampar > Esperar) ate ser solto. O motor apaga o
  -- botao com o grupo "em batalha" ou "anexado" (sobra da batalha perdida): solta os dois
  if not P.captorId and agora - (P.campT or -1e9) > 1000 then
    P.campT = agora
    local okO, op = pcall(game.party_get_battle_opponent, 0, mp)
    op = okO and co_num(op) or -1
    local okT, at = pcall(game.party_get_attached_to, 0, mp)
    at = okT and co_num(at) or -1
    -- v121: so se a marca continuar 1 s depois, com o mapa rodando: ai nao ha mais encontro que o motor va encerrar
    if op >= 0 and P.campOp == op then pcall(COOP_YAMA.sair, mp, true) end
    P.campOp = op
    if at >= 0 then pcall(game.party_detach, mp) end
    if not P.campLog then
      P.campLog = true
      log(string.format("batalha: preso pelo outro jogador: acampar liberado (meu grupo em batalha com %d, anexado a %d)", op, at))
    end
  end
  -- v108: "-2" = preso pelo outro jogador (ele me mostra na aba de prisioneiros); preso por um grupo NPC = "-3"
  CO.meuEstado, CO.meuEstadoT = P.captorId and "preso:-3" or "preso:-2", agora
  if agora - (P.ignT or -1e9) > 3000 then
    P.ignT = agora
    local sc = CO.script("script_set_parties_around_player_ignore_player")
    if sc then pcall(game.call_script, sc, 8, 1) end
  end
  if agora - (P.avisoT or -1e9) > 60000 then
    P.avisoT = agora
    local falta = P.ateMeu - (tonumber(data) or 0)
    if P.ateOutro and fresco then falta = math.min(falta, P.ateOutro - CO.peerData) end
    pcall(game.display_message, TR("Voce e prisioneiro de " .. tostring(P.captor) .. ". Faltam cerca de " ..
          math.max(1, math.ceil(falta)) .. " hora(s) para voce escapar.",
          "You are a prisoner of " .. tostring(P.captor) .. ". About " ..
          math.max(1, math.ceil(falta)) .. " hour(s) left until you escape.",
      tostring(P.captor) .. " sizi esir tutuyor. Ka\195\167man\196\177za yakla\197\159\196\177k " ..
          math.max(1, math.ceil(falta)) .. " saat kald\196\177."), 0xFFAA33)
  end
end

-- v88 (PC2, a cada tick do mapa): enquanto o personagem e o estado do PC2 ainda nao foram aplicados (~3 s depois de
-- entrar no mundo), o PC2 fica PARADO onde o save o pos (no lugar do PC1), ninguem o ataca, nenhum encontro abre e,
-- no PC1, a party dele fica escondida (estado "carregando:-2"). Quando o estado e aplicado, ele vai para a posicao
-- dele, volta a aparecer e fica livre.
function CO.carregando_tick(agora)
  local c = game.const
  local mp = c.p_main_party
  -- v93: sem personagem para ESTE mundo (ou mundo sem id) o PC2 tambem fica parado: jogar com a copia do personagem
  -- do host estragaria o mundo; avisa o que fazer a cada 20 s
  if CO.e2 == "esperando" or CO.e2 == "sem_perfil" then
    if CO.e2 == "sem_perfil" and CO.criar_abrir(agora) then return end                  -- v136: cria dentro do jogo
    if CO.e2 == "sem_perfil" and agora - (CO.semPerfilAvisoT or -1e9) > 20000 then
      CO.semPerfilAvisoT = agora
      local msg
      if PERFIL_MOTIVO == "sem_id" then
        msg = TR("Este mundo do host ainda nao tem identificacao. Volte ao menu principal e entre de novo no mundo do host.",
                 "This host world has no id yet. Go back to the main menu and join the host's world again.",
      "Host'un bu d\195\188nyas\196\177n\196\177n hen\195\188z kimli\196\159i yok. Ana men\195\188ye d\195\182n\195\188n ve host'un d\195\188nyas\196\177na tekrar girin.")
      else
        msg = TR("Voce ainda nao tem personagem neste mundo. A criacao vai abrir; se nao abrir, saia e entre de novo no mundo.",
                 "You have no character in this world yet. The creation will open; if it does not, leave and join the world again.",
      "Bu d\195\188nyada hen\195\188z karakteriniz yok. Karakter olu\197\159turma a\195\167\196\177lacak; a\195\167\196\177lmazsa d\195\188nyadan \195\167\196\177k\196\177p tekrar girin.")
      end
      pcall(game.display_message, msg, 0xFFAA33)
    end
    if not CO.carrega then
      local x, y = pvp_pos(mp)
      CO.carrega = { x = x, y = y, ignT = -1e9 }
      CO.meuEstado, CO.meuEstadoT = "carregando:-2", agora
      pcall(CO.estado_enviar)
      log("perfil: carregando o personagem: parado e escondido do outro jogador ate terminar")
    end
    local K = CO.carrega
    if K.x then pvp_ir(mp, K.x, K.y) end
    pcall(game.party_set_ai_behavior, mp, c.ai_bhvr_hold or 0)
    pcall(game.party_set_ai_object, mp, -1)
    CO.meuEstado, CO.meuEstadoT = "carregando:-2", agora
    if agora - K.ignT > 1000 then
      K.ignT = agora
      local sc = CO.script("script_set_parties_around_player_ignore_player")
      if sc then pcall(game.call_script, sc, 8, 1) end
    end
  elseif CO.carrega then
    CO.carrega = nil
    if CO.meuEstado == "carregando:-2" then CO.meuEstado = nil end
    pcall(CO.estado_enviar)
    log("perfil: personagem pronto (" .. tostring(CO.e2) .. "): livre e visivel para o outro jogador")
  end
end

-- ---------- quem aplica e quando ----------
function CO.pvp_tick(agora, data)
  if not constantes_ok() then return end
  local papel = ultimoStatus and ultimoStatus.role
  if not CO.pvpIni then
    CO.pvpIni, CO.pvpMundoT = true, agora
    math.randomseed(math.floor(getTime()) % 1000003 + 7919)
    math.random(); math.random()
    CO.pvpMundo = CO.mundo_id("join")                   -- so le (o host cria o id no proprio tick dele)
    CO.preso_carregar(CO.pvpMundo, data)
    if papel == "join" or not papel then
      local R = CO.pvp_res_ler(ler(CO.PVP_PENDENTE))
      if R and not CO.pvp_ja_aplicado(R.id) then CO.pvpPend = R end
    end
  end
  if papel == "join" then
    if CO.pvpPend and CO.e2 == "aplicado" then
      local R = CO.pvpPend
      CO.pvpPend = nil
      if tostring(R.mundo) == tostring(CO.mundo_id("join")) and not CO.pvp_ja_aplicado(R.id) then
        escrever(CO.PVP_APLICADO, R.id)
        local ok, err = pcall(CO.pvp_aplicar, R, 1, data)
        if not ok then log("batalha: erro ao aplicar o resultado: " .. tostring(err)) end
        CO.pc2_salvar()
        if perfilEstado == "aplicado" then pcall(salvar_perfil) end
      end
      escrever(CO.PVP_PENDENTE, "")
      CO.ev_enviar("pvpres_ok", R.id)
    elseif CO.pvpPend and CO.e2 == "sem_perfil" then
      -- v78: sem personagem proprio (sem coop_perfil.txt) o PC2 joga com a copia do personagem do host: nao aplica,
      -- mas confirma (antes o PC1 reenviava o resultado para sempre)
      local R = CO.pvpPend
      CO.pvpPend = nil
      escrever(CO.PVP_APLICADO, R.id)
      escrever(CO.PVP_PENDENTE, "")
      CO.ev_enviar("pvpres_ok", R.id)
      log("batalha: resultado " .. tostring(R.id) .. " nao aplicado (sem coop_perfil.txt neste PC)")
    end
  elseif not CO.pvpHostFeito and (papel == "host" or agora - CO.pvpMundoT > 10000) then
    CO.pvpHostFeito = true
    local R = CO.pvp_res_ler(ler(CO.PVP_RES))
    local mundo = tostring(CO.mundo_id("join"))
    if R and tostring(R.mundo) ~= mundo then
      log("batalha: resultado " .. tostring(R.id) .. " e de outro mundo (" .. tostring(R.mundo) .. ", aqui " .. mundo .. "); ignorado")
    elseif R and not CO.pvp_ja_aplicado(R.id) then
      escrever(CO.PVP_APLICADO, R.id)
      local ok, err = pcall(CO.pvp_aplicar, R, 0, data)
      if not ok then log("batalha: erro ao aplicar o resultado: " .. tostring(err)) end
      autosave()
      CO.pvpEnviar = R
    elseif R and aparar(ler(CO.PVP_CONFIRMADO) or "") ~= tostring(R.id) then
      CO.pvpEnviar = R                                  -- v72: ja aplicado aqui, mas o PC2 ainda nao confirmou
    end
  end
  -- v130: resultado aplicado: as batalhas do mapa voltam a andar
  if CO.conjTrava and not CO.batalha and (papel == "join" or CO.pvpHostFeito) then
    CO.conjTrava = nil
    pcall(CO.esp_marca, (CO.conectado and repDono ~= papel) and 1 or 0)
    log("batalha conjunta: terminou; as batalhas do mapa voltam a andar")
  end
  -- PC1: manda o resultado ao PC2 ate ele confirmar
  if CO.pvpEnviar and CO.conectado and ghost and fantasma_vivo() and agora - (CO.pvpEnvT or -1e9) > 25000 then
    CO.pvpEnvT = agora
    CO.ev_enviar("pvpres", CO.pvp_compacto(CO.pvpEnviar))
  end
  CO.preso_tick(agora, data)
end

-- v65: o menu "Carregando batalha..." abriu (init). reg0 = 1: seguir para a batalha; 0: veio de um save -> mapa
function coop_ir_batalha_init()
  local b = CO.batalha
  game.reg0 = 0
  if not b then return end
  if b.loc then
    -- v96: duelo na mesma janela. "local": a opcao "Para a batalha" (escolhida sozinha) abre a arena;
    -- "missao"/"fim": o duelo acabou e o jogo voltou a este menu -> mundo
    if b.fase == "local" then game.reg0 = 4; return end
    if b.fase == "missao" or b.fase == "fim" then CO.dl_volta(b); return end
  end
  if b.fase == "ir" then
    -- v69: o salvamento acontece no MAPA aberto (nao dentro deste menu): reg0 = 0 fecha o menu e volta ao mapa;
    -- o gatilho do mapa salva (CO.batalha_mapa) e abre este menu de novo, agora so para sair
    b.fase, b.tm = "mapa", nil
    -- v95: copia de batalha (o mundo fica aberto). lua\coop_sem_copia.txt = jeito antigo (sair do mundo)
    b.copia = (not b.loc) and (ler("coop_sem_copia.txt") == nil)
    if not b.copia and not b.loc then
      -- v92: "|b" = indo para a batalha (o auxiliar tira a tela preta se a batalha nao abrir em 45 s)
      escrever("coop_cobrir.txt", "1|" .. TR("Carregando batalha...", "Loading battle...", "Sava\197\159 y\195\188kleniyor...") .. "|b\r\n")   -- v67/v89
    end
  end
  if b.fase == "saindo" then game.reg0 = 1 end
  if b.fase == "copia" then                          -- v95: o mundo fica neste menu (parado) com a tela por cima
    game.s12 = CO.copia_texto("abrindo")
    game.reg0 = 2
  end
end

function coop_batalha_indo()
  local b = CO.batalha
  game.reg0 = (b and b.fase == "saindo") and 1 or ((b and b.fase == "copia") and 2 or 0)
  if b and b.loc and b.fase == "local" then game.reg0 = 3 end   -- v96: abrir a arena do duelo
end

-- v95: texto da tela do mundo enquanto a batalha roda na outra janela
function CO.copia_texto(estado)
  if estado == "batalha" or estado == "fim" then
    return TR("Batalha em andamento na outra janela do jogo.^O mundo fica parado ate a batalha acabar.",
              "Battle in progress in the other game window.^The world stays paused until the battle ends.",
      "Sava\197\159 oyunun di\196\159er penceresinde s\195\188r\195\188yor.^Sava\197\159 bitene kadar d\195\188nya durur.")
  end
  return TR("Abrindo a batalha em outra janela do jogo...^O mundo fica parado ate a batalha acabar.",
            "Opening the battle in another game window...^The world stays paused until the battle ends.",
      "Sava\197\159 oyunun ba\197\159ka bir penceresinde a\195\167\196\177l\196\177yor...^Sava\197\159 bitene kadar d\195\188nya durur.")
end

-- v95 (jogo do mundo, a cada quadro da tela "batalha em andamento"). reg0: 1 = acabou (volta ao mapa);
-- 2 = a copia falhou (sai do mundo, jeito antigo). reg1 = 1: texto novo em s12.
function coop_em_batalha_tick()
  game.reg0, game.reg1 = 0, 0
  local b = CO.batalha
  if not (b and b.fase == "copia") then game.reg0 = 1; return end
  local agora = getTime()
  local txt = aparar(ler("coop_copia.txt") or "")
  local estado = txt:match("^(%a+)") or ""
  if estado ~= b.copiaEst then
    b.copiaEst = estado
    log("batalha: copia de batalha: " .. (txt ~= "" and txt or "(vazio)"))
    game.s12, game.reg1 = CO.copia_texto(estado), 1
  end
  if estado == "erro" then
    -- a copia nao abriu: volta ao jeito antigo (sai do mundo e conecta pelo menu principal)
    log("batalha: a copia de batalha falhou; saindo do mundo como antes")
    b.fase, b.copia = "saindo", false
    escrever("coop_copia.txt", "")
    escrever("coop_cobrir.txt", "1|" .. TR("Carregando batalha...", "Loading battle...", "Sava\197\159 y\195\188kleniyor...") .. "|b\r\n")
    game.reg0 = 2
    return
  end
  if estado == "batalha" then b.entrouT = b.entrouT or agora end
  if estado == "fechada" or (b.fimT and agora - b.fimT > 15000) then
    CO.batalha_copia_fim(b)
    game.reg0 = 1
    return
  end
  -- a copia nao entrou na batalha em 3 min: desiste (o auxiliar fecha a copia)
  if not b.entrouT and not b.fimT and agora - (b.copiaT or agora) > 180000 then
    log("batalha: a copia nao entrou na batalha em 3 min; desistindo")
    enviar_comando("copia_fechar")
    b.fimT = agora
  end
end

-- v95: a batalha acabou e a copia fechou: o mundo continua de onde parou (sem carregar save nem reconectar)
function CO.batalha_copia_fim(b)
  CO.batalha, CO.saindo = nil, false
  escrever("coop_copia.txt", "")
  if b.papel == "host" then enviar_comando("batalha_parar") end
  CO.pvpHostFeito = false                            -- o host le o resultado de novo (aplica e manda ao PC2)
  CO.pvpMundoT = getTime()
  CO.livreAte = getTime() + 20000                    -- v92: estado velho do outro jogador nao me prende
  log("batalha: de volta ao mundo (copia de batalha fechada); o resultado e aplicado agora")
end

-- =====================================================================================
-- v96: DUELO NA MESMA JANELA. Nada de servidor, lista de servidores ou segunda copia do jogo: cada jogo abre o duelo
-- como uma missao normal (o mundo fica na memoria, parado no menu "Carregando batalha...") e volta direto ao mapa.
-- O outro jogador e um BONECO (tropa coop_pvp_jogador com o equipamento e as habilidades de luta dele) que repete o
-- que o PC dele manda ~20 vezes por segundo pelo auxiliar (lua\coop_dl_out.txt -> lua\coop_dl_in.txt do outro):
-- posicao, direcao, vida, golpe (preparando/soltando e a direcao), defesa e arma na mao.
-- QUEM APANHA DECIDE: o golpe do boneco em mim vale de verdade (o motor calcula aqui, contra a minha defesa de
-- verdade); o meu golpe no boneco nao tira vida (quem decide e o PC dele, onde o boneco sou eu). Quem cai avisa.
-- O host grava o resultado no mesmo formato do servidor (coop_pvp_resultado.txt) e o resto continua como antes
-- (o host aplica e manda ao PC2). lua\coop_duelo_servidor.txt = duelo no servidor (copia de batalha, v95).
-- v98: BATALHA NORMAL (ataque no mapa) NA MESMA JANELA, com o mesmo motor. Cada PC cria os SEUS soldados (de
-- verdade, no comando dele) e bonecos dos soldados do outro (mesma tropa, time 1), que repetem o que a mensagem diz.
-- Regras do servidor: cotas pelo tamanho escolhido, reforco quando o campo cai abaixo de 60% (10 s entre ondas),
-- ferido/morto pela Cirurgia, fuga com Tab (pergunta do jogo base), prisao 33% na derrota.
-- O golpe de um boneco nos meus so vale se o soldado de verdade estava atacando (nos ultimos 3 s).
-- Cena do campo: a do host com a mesma semente de terreno nos dois e o PC2 no ponto do mapa do host (o jogo base
-- gera o terreno por ali); a altura do chao em 9 pontos vai na mensagem para conferir.
-- lua\coop_batalha_servidor.txt = batalha no servidor (copia de batalha, v95). A conjunta e o cerco seguem no servidor.
-- Mensagem: did;st;venc;cena;x;y;z;giro;vida;golpe;dir;defesa;dirdef;arma0;arma1;equip;habil;nome;rosto;sexo;seq;
--           [batalha: tropas;vivos/reserva/ko;mortos;feridos;fuga;terreno;]#
--   st: 0 = indo para a arena, 1 = na arena, 2 = caiu (batalha: meu lado acabou), 3 = desistiu/recuou (Tab),
--   4 = saiu. venc (do host): -9 = ainda nao. cena (batalha): cena/semente/cota0/cota1/tamanho/mapaX/mapaY
--   tropas: agente:tropa:x:y:z:giro:vida:golpe:dir:defesa:arma:montado separados por "/" (x, y, z em decimetros)
-- =====================================================================================
CO.DL_OUT, CO.DL_IN = "coop_dl_out.txt", "coop_dl_in.txt"
CO.DL_ENVIO = 40                 -- ms entre mensagens (~25 por segundo; v97: era 50)
CO.BL_ENVIO = 60                 -- v98: na batalha (a mensagem leva todos os soldados)
CO.DL_SEM_OUTRO = 90000          -- ms esperando o outro entrar na arena
CO.DL_SILENCIO = 20000           -- ms sem mensagem do outro (depois de ele entrar) = fim sem vencedor
CO.DL_SAIR = 5000                -- ms entre o fim do duelo e a volta ao mundo (v101: 5 s, como no servidor)
CO.BL_GOLPE = 3000               -- v98: ms em que o golpe de um boneco ainda vale depois do ataque de verdade
CO.BL_DEF_JANELA = 250           -- v116: golpe nele que chega ate 250 ms depois de ele defender = defendido
-- habilidades que mudam a luta do boneco (ids de header_skills.py): golpe poderoso, puxada, arremesso, atletismo,
-- escudo, pele de ferro
CO.DL_HAB = { 35, 33, 34, 25, 26, 36 }

function CO.dl_ativo() return ler("coop_duelo_servidor.txt") == nil end
function CO.bl_ativo() return ler("coop_batalha_servidor.txt") == nil end

function CO.dl_limpo(s) return (tostring(s or ""):gsub("[;#|\r\n]", " ")) end

-- forca, agilidade, habilidades de CO.DL_HAB e as 6 proficiencias de armas de uma tropa
function CO.dl_hab_texto(T)
  local t = {}
  for a = 0, 1 do
    local ok, v = pcall(game.store_attribute_level, 0, T, a)
    t[#t + 1] = (ok and co_num(v)) or -1
  end
  for _, s in ipairs(CO.DL_HAB) do
    local ok, v = pcall(game.store_skill_level, 0, s, T)
    t[#t + 1] = (ok and co_num(v)) or -1
  end
  for w = 0, 5 do
    local ok, v = pcall(game.store_proficiency_level, 0, T, w)
    t[#t + 1] = (ok and co_num(v)) or -1
  end
  return table.concat(t, ",")
end

-- deixa a tropa T com os valores de CO.dl_hab_texto do outro jogador
function CO.dl_hab_aplicar(T, txt)
  local v = {}
  for n in tostring(txt or ""):gmatch("-?%d+") do v[#v + 1] = tonumber(n) end
  if #v < 2 + #CO.DL_HAB + 6 then return end
  local function ajustar(okA, atual, alvo, f)
    atual = okA and co_num(atual)
    if atual and alvo and alvo >= 0 and alvo ~= atual then pcall(f, alvo - atual) end
  end
  for a = 0, 1 do
    local ok, cur = pcall(game.store_attribute_level, 0, T, a)
    ajustar(ok, cur, v[a + 1], function(d) game.troop_raise_attribute(T, a, d) end)
  end
  for i, s in ipairs(CO.DL_HAB) do
    local ok, cur = pcall(game.store_skill_level, 0, s, T)
    ajustar(ok, cur, v[2 + i], function(d) game.troop_raise_skill(T, s, d) end)
  end
  for w = 0, 5 do
    local ok, cur = pcall(game.store_proficiency_level, 0, T, w)
    ajustar(ok, cur, v[2 + #CO.DL_HAB + 1 + w], function(d) game.troop_raise_proficiency_linear(T, w, d) end)
  end
end

-- v98: meus soldados que podem lutar (sem herois nem feridos), um id de tropa por soldado, na ordem das pilhas
function CO.bl_lista()
  local L, P = {}, game.const.trp_player
  for tr, n in CO.pilhas(game.const.p_main_party, true):gmatch("(%d+)%.(%d+)") do
    tr = tonumber(tr)
    local ok, heroi = pcall(game.troop_is_hero, tr)
    if tr ~= P and not (ok and heroi == true) then
      for _ = 1, tonumber(n) do L[#L + 1] = tr end
    end
  end
  return L
end

-- v129: os meus soldados e, na conjunta, os aliados que lutavam comigo na batalha do jogo base (guarnicao, lordes):
-- marcados com + CO.ALIADO, entram misturados (na proporcao de cada um) e rodam no meu PC, no time 2 (aliados)
CO.ALIADO = 1000000
function CO.bl_reserva()
  local D, L = CO.dl, CO.bl_lista()
  D.aliA, D.aliBaixas = {}, { m = {}, f = {} }
  local tar = D.conj and CO.TAREFA[D.conj.modo]                       -- v135: covil: 6 soldados cada um; emboscada e fuga: nenhum
  if tar then for i = #L, tar[2] + 1, -1 do L[i] = nil end end
  if not (D.conj and D.donoNpc and D.conj.atp ~= "") then return L end
  local A, R, i, j = CO.bl_lista_npc(D.conj.atp), {}, 1, 1
  while i <= #L or j <= #A do
    -- v131: um meu, um aliado (era na proporcao: com a guarnicao grande quase nenhum soldado meu nascia comigo)
    if j > #A or (i <= #L and i <= j) then R[#R + 1] = L[i]; i = i + 1
    else R[#R + 1] = A[j] + CO.ALIADO; j = j + 1 end
  end
  log("batalha conjunta: " .. #A .. " aliado(s) lutam ao meu lado")
  return R
end

-- v131: tropas do outro que podem lutar, da mensagem mais nova (CO.outroTs so atualiza no mapa: com o host parado no
-- menu do encontro, 6 soldados do PC2 contavam como 0)
function CO.outro_ts()
  local ts = tostring(ler("coop_in.txt") or ""):match("|ts|([%d%.,]*)")
  if ts then CO.outroTs = ts end
  return tostring(CO.outroTs or CO.ghTp or "")
end

-- v131: vagas da conjunta. A proporcao dos exercitos dava 1 vaga (so o jogador) contra um exercito grande e as tropas
-- dele nunca nasciam: cada jogador leva pelo menos 1/4 do tamanho (ou tudo o que tem). O excesso sai de quem tem mais
-- vagas acima do proprio minimo. n, c: por lado (0, 1 jogadores; 2 = NPC)
function CO.conj_vagas(n, c, tam)
  local m = {}
  for l = 0, 2 do
    m[l] = (n[l] > 0) and math.max(1, math.min(n[l], math.floor(tam / 4))) or 0
    if l < 2 then c[l] = math.max(c[l], m[l]) end
  end
  while c[0] + c[1] + c[2] > tam do
    local x
    for l = 0, 2 do if c[l] > m[l] and (not x or c[l] - m[l] > c[x] - m[x]) then x = l end end
    if not x then break end
    c[x] = c[x] - 1
  end
  return c
end

-- v98 (host): cena da batalha + semente do terreno + cotas (como PVP.cotas no servidor) + meu ponto no mapa
function CO.bl_cena(nMeus)
  local n0, n1 = nMeus + 1, 1
  for tr, n in CO.outro_ts():gmatch("(%d+)%.(%d+)") do
    local ok, heroi = pcall(game.troop_is_hero, tonumber(tr))
    if not (ok and heroi == true) then n1 = n1 + tonumber(n) end
  end
  local tam = CO.tamanho_batalha()
  local c0 = math.floor(tam * n0 / (n0 + n1) + 0.5)
  c0 = math.max(1, math.min(n0, c0))
  local c1 = math.max(1, math.min(n1, tam - c0))
  c0 = math.max(1, math.min(n0, tam - c1))
  local mx, my = 0, 0
  if pcall(game.party_get_position, 0, game.const.p_main_party) then mx, my = game.pos0.o.x, game.pos0.o.y end
  log(string.format("batalha: tamanho %d | eu: %d em campo de %d | %s: %d em campo de %d", tam, c0, n0,
      co_nomeJ(), c1, n1))
  -- v100: cena FIXA (sem sf_randomize): o chao e igual nos dois PCs. As random_multi_* sorteiam o terreno de novo em
  -- cada PC (no teste das 19:21, 7 de 9 pontos do chao diferentes). Reserva: a aleatoria, se o modulo for antigo.
  local cena = CO.pvp_cena()
  local fixa = (cena == "random_multi_steppe_medium") and "coop_pvp_steppe" or "coop_pvp_plain"
  if CO.id("ID_scenes.py", "scn_" .. fixa) then cena = fixa end
  return string.format("%s/%d/%d/%d/%d/%.3f/%.3f", cena, math.random(1, 99999), c0, c1, tam, mx, my)
end

function CO.dl_cena_ler(txt)
  local v = {}
  for p in (tostring(txt or "") .. "/"):gmatch("([^/]*)/") do v[#v + 1] = p end
  return { nome = v[1], semente = tonumber(v[2] or ""), c0 = tonumber(v[3] or ""), c1 = tonumber(v[4] or ""),
           tam = tonumber(v[5] or ""), mx = tonumber(v[6] or ""), my = tonumber(v[7] or ""),
           c2 = tonumber(v[8] or "") }
end

-- v106: soldados do grupo NPC (lordes primeiro, como no servidor)
function CO.bl_lista_npc(txt)
  local L, H = {}, {}
  for str, ssz in tostring(txt or ""):gmatch("(%d+)%.(%d+)") do
    local tr, n = tonumber(str), tonumber(ssz)
    local okH, heroi = pcall(game.troop_is_hero, tr)
    if okH and heroi == true then H[#H + 1] = tr else for _ = 1, n do L[#L + 1] = tr end end
  end
  for i = #H, 1, -1 do table.insert(L, 1, H[i]) end
  return L
end

-- v106 (host): cena da conjunta + cotas por lado (como PVP.cotas no servidor: por TIME, cada jogador conta 1; a cota do
-- time e dividida entre os lados dele pelo tamanho de cada um). Campo: cena fixa com semente; vila/cerco: a cena da
-- batalha do jogo base (a mesma dos dois)
function CO.bl_cena_conj(nMeus)
  local D = CO.dl
  local Cj = D.conj
  local outro = 1 - D.lado
  local tpOutro = (outro == Cj.ini) and Cj.ftp or CO.outro_ts()
  local n = { [D.lado] = nMeus + 1, [outro] = 1, [2] = #CO.bl_lista_npc(Cj.ntp) }
  for tr, k in tpOutro:gmatch("(%d+)%.(%d+)") do
    local ok, heroi = pcall(game.troop_is_hero, tonumber(tr))
    if not (ok and heroi == true) then n[outro] = n[outro] + tonumber(k) end
  end
  if CO.TAREFA[Cj.modo] then n[outro] = math.min(n[outro], 1 + CO.TAREFA[Cj.modo][2]) end      -- v135
  if outro == Cj.ini then n[outro] = n[outro] + #CO.bl_lista_npc(Cj.atp) end       -- v129: os aliados dele
  -- v108: cerco tambem respeita o tamanho escolhido (no maximo 120, como no servidor)
  local tam = PVP.CERCO[Cj.modo] and math.min(PVP.TAM_CERCO, CO.tamanho_batalha()) or CO.tamanho_batalha()
  local nt = { [0] = 0, [1] = 0 }
  for l = 0, 2 do nt[Cj.time[l]] = nt[Cj.time[l]] + n[l] end
  local n0, n1 = math.max(1, nt[0]), math.max(1, nt[1])
  local c0 = math.max(1, math.min(n0, math.floor(tam * n0 / (n0 + n1) + 0.5)))
  local c1 = math.max(1, math.min(n1, tam - c0))
  c0 = math.max(1, math.min(n0, tam - c1))
  local ct = { [0] = c0, [1] = c1 }
  local c = {}
  for l = 0, 2 do
    local t = Cj.time[l]
    c[l] = (n[l] > 0) and math.max(1, math.min(n[l], math.floor(ct[t] * n[l] / math.max(1, nt[t]) + 0.5))) or 0
  end
  c = CO.conj_vagas(n, c, tam)
  if Cj.modo == "covil" then c[2] = math.max(1, math.ceil(n[2] / 2)) end           -- v135: o resto chega em ondas
  local nome, semente, mx, my = Cj.cena, 0, "", ""
  if Cj.modo == "campo" or not nome or nome == "" or nome:match("^#") then
    local cena = CO.pvp_cena()
    local fixa = (cena == "random_multi_steppe_medium") and "coop_pvp_steppe" or "coop_pvp_plain"
    nome = CO.id("ID_scenes.py", "scn_" .. fixa) and fixa or cena
    semente = math.random(1, 99999)
    if pcall(game.party_get_position, 0, game.const.p_main_party) then
      mx, my = string.format("%.3f", game.pos0.o.x), string.format("%.3f", game.pos0.o.y)
    end
  end
  log(string.format("batalha conjunta: tamanho %d | lado 0: %d de %d | lado 1: %d de %d | %s: %d de %d", tam,
      c[0], n[0], c[1], n[1], Cj.nomeN, c[2], n[2]))
  return string.format("%s/%d/%d/%d/%d/%s/%s/%d", nome, semente, c[0], c[1], tam, mx, my, c[2])
end

-- os dois PCs, ao aceitar o duelo ou a batalha (CO.batalha_preparar). bat = batalha normal (v98)
function CO.dl_preparar(b, bat, cj)
  escrever(CO.DL_IN, "")
  local P = game.const.trp_player
  game.str_store_troop_name(5, P)
  CO.dl = { papel = b.papel, st = 0, venc = -9, t0 = getTime(), eq = CO.meu_eq(), hab = CO.dl_hab_texto(P),
            nome = CO.dl_limpo(game.s5), linhas = {}, batalha = bat and true or nil }
  local D = CO.dl
  -- v106: lado (host 0, PC2 1) e time. Na conjunta: lado 2 = o grupo NPC; o time de cada lado como no servidor
  -- (quem estava na batalha = time 0, o NPC = time 1, no cerco ao contrario); o NPC roda no PC de quem estava na
  -- batalha (dono), e o outro PC ve bonecos dele
  D.lado = (b.papel == "host") and 0 or 1
  D.meuTime = D.lado
  if cj then
    local ini = tonumber(cj.ini) or 0
    local modo = (cj.modo and cj.modo ~= "") and cj.modo or "campo"
    local tF = (PVP.CERCO[modo] and not cj.def) and 1 or 0       -- v129: def = quem comecou defende as muralhas
    D.conj = { pos = cj.pos, npos = cj.npos, def = cj.def, atp = tostring(cj.atp or ""), agr = tostring(cj.agr or ""), ngr = tostring(cj.ngr or ""), ini = ini, apoio = cj.apoio, npc = cj.npc, modo = modo, tipo = cj.tipo or "grupo",
               nomeN = CO.dl_limpo(cj.nomeN or ""), ntp = tostring(cj.ntp or ""), ftp = tostring(cj.ftp or ""),
               cena = cj.cena, time = { [ini] = tF, [1 - ini] = (cj.apoio == "jog") and tF or (1 - tF), [2] = 1 - tF } }
    D.meuTime = D.conj.time[D.lado]
    D.donoNpc = (D.lado == ini)
    if D.donoNpc then
      D.npcRes, D.npcFila, D.npcMeus, D.npcBaixas, D.contN = CO.bl_lista_npc(D.conj.ntp), {}, {}, { m = {}, f = {} }, 0
    end
    log("batalha conjunta (mesma janela): modo " .. modo .. ", cena " .. tostring(cj.cena) .. ", eu lado " .. D.lado ..
        " time " .. D.meuTime .. ", o outro time " .. D.conj.time[1 - D.lado] .. ", " .. D.conj.nomeN .. " time " ..
        D.conj.time[2] .. (D.donoNpc and (" (no meu PC: " .. #D.npcRes .. " soldado(s))") or " (no PC do outro)"))
  end
  -- v97: rosto e sexo do meu personagem (o boneco no outro PC fica igual a mim)
  local okF, face = pcall(face_ler, 0)
  D.face = (okF and face and face:match("^[%xx]+$")) and face or ""
  local okS, sexo = pcall(game.troop_get_type, 0, P)
  D.sexo = (okS and co_num(sexo)) or 0
  if bat then
    D.reserva, D.fila, D.cir = CO.bl_reserva(), {}, CO.minha_cirurgia()
    D.baixas = { m = {}, f = {} }
    D.meus, D.bons, D.bonDe, D.bonCav, D.matar, D.mortosK, D.mortes = {}, {}, {}, {}, {}, {}, {}
  end
  if b.papel == "host" then
    D.did = tostring(math.floor(getTime())) .. tostring(math.random(100, 999))
    if D.conj then
      D.cena = CO.bl_cena_conj(#D.reserva)
    else
      D.cena = bat and CO.bl_cena(#D.reserva) or CO.duelo_cena()
    end
  end
  CO.dl_enviar(true)
  log("batalha: " .. (bat and ("batalha na mesma janela (sem servidor); " .. #D.reserva .. " soldado(s) meus")
      or "duelo na mesma janela (sem servidor)") .. (D.cena and (", cena " .. D.cena) or ""))
end

function CO.bl_lista_txt(t)
  local L = {}
  for tr, n in pairs(t or {}) do if n > 0 then L[#L + 1] = tr .. "." .. n end end
  return table.concat(L, ",")
end

function CO.dl_enviar(forcar)
  local D = CO.dl
  if not D then return end
  local agora = getTime()
  if not forcar and agora - (D.envT or -1e9) < (D.batalha and CO.BL_ENVIO or CO.DL_ENVIO) then return end
  D.envT = agora
  local function n(v, casas)
    if v == nil then return "" end
    return string.format("%." .. (casas or 0) .. "f", v)
  end
  local L = { D.did or "", D.st or 0, D.venc or -9, D.cena or "", n(D.x, 2), n(D.y, 2), n(D.z, 2), n(D.giro, 1),
              n(D.vida), n(D.golpe), n(D.dir), n(D.def), n(D.ddir), n(D.w0), n(D.w1), D.eq or "", D.hab or "",
              D.nome or "", D.face or "", D.sexo or 0, (D.seq or 0) .. ":" .. math.floor(agora) .. ":" .. (D.ger or 0) }
  if D.batalha then
    -- v98: meus soldados, quantos tenho, baixas, fuga e o chao (para conferir o terreno)
    if D.iniciou then pcall(CO.bl_ler_tropas) end
    L[#L + 1] = D.trTxt or ""
    L[#L + 1] = ((D.nVivos or 0) + ((D.iniciou and not D.ko) and 1 or 0)) .. "/" ..
                (#(D.fila or {}) + #(D.reserva or {})) .. "/" .. (D.ko and 1 or 0)
    L[#L + 1] = CO.bl_lista_txt(D.baixas.m)
    L[#L + 1] = CO.bl_lista_txt(D.baixas.f)
    L[#L + 1] = D.fuga or ""
    L[#L + 1] = D.terreno or ""
  end
  L[#L + 1] = CO.dl_tiros_txt(agora)               -- v102: tiros (duelo: campo 22; batalha: campo 28)
  if D.conj then
    -- v106: campos 29-31 = o NPC (so o dono manda; o outro manda vazio)
    if D.donoNpc and D.iniciou then
      L[#L + 1] = (D.nVivosN or 0) .. "/" .. (#D.npcFila + #D.npcRes) .. "/" .. (CO.bl_npc_acabou() and 1 or 0)
      L[#L + 1] = CO.bl_lista_txt(D.npcBaixas.m)
      L[#L + 1] = CO.bl_lista_txt(D.npcBaixas.f)
    else
      for _ = 1, 3 do L[#L + 1] = "" end
    end
  elseif D.batalha then
    for _ = 1, 3 do L[#L + 1] = "" end
  end
  if D.batalha then
    -- v107: campo 32 = quem matou cada um dos meus que caiu nos ultimos 8 s ("agente=codigo/...", "j" = eu)
    local M = {}
    for k, v in pairs(D.mortes or {}) do
      if agora - v.t > 8000 then D.mortes[k] = nil else M[#M + 1] = k .. "=" .. v.c end
    end
    L[#L + 1] = table.concat(M, "/")
  end
  -- v115b: golpes dos meus nos bonecos dele (id.agente_dele.dano.quem; v116: agente "j"/"J" = ele), repetidos por
  -- 2 s (a mensagem e um estado: uma que nao chegou e coberta pela seguinte; o outro PC ignora id repetido).
  -- Batalha: campo 33; v116: duelo: campo 23
  local G = {}
  for i = #(D.golpesOut or {}), 1, -1 do
    local g = D.golpesOut[i]
    if agora - g.t > 2000 then table.remove(D.golpesOut, i) else G[#G + 1] = g.txt end
  end
  L[#L + 1] = table.concat(G, "/")
  if D.batalha then
    L[#L + 1] = tostring(D.montado or 1)           -- v116: campo 34 = estou a cavalo (1) ou a pe (0)
    local B = D.aliBaixas                          -- v129: campo 35 = baixas dos aliados (mortos/feridos)
    L[#L + 1] = B and (CO.bl_lista_txt(B.m) .. "/" .. CO.bl_lista_txt(B.f)) or "/"
  end
  L[#L + 1] = "#"
  -- v97: contador: a mensagem muda sempre (o auxiliar so manda o que mudou; parado = nada chegava = "sem resposta")
  D.seq = ((D.seq or 0) + 1) % 100000
  D.nEnv = (D.nEnv or 0) + 1
  escrever(CO.DL_OUT, table.concat(L, ";") .. "\r\n")
end

-- mensagem nova do outro PC -> CO.dl.O
function CO.dl_receber(agora)
  local D = CO.dl
  local bruto = ler(CO.DL_IN)
  if not bruto or bruto == D.inBruto then return end
  D.inBruto = bruto
  local corpo = bruto:match("^%d+|(.-);#")             -- sem o "#" do fim = arquivo lido pela metade
  if not corpo then return end
  local f = {}
  for v in (corpo .. ";"):gmatch("([^;]*);") do f[#f + 1] = v end
  local did, st = f[1], tonumber(f[2]) or 0
  if did == "C" then return end                        -- v117: mensagem da cidade (CO.cd_receber), nao de duelo
  if D.did then
    if did ~= D.did then return end
  else
    -- PC2: adota o duelo novo do host (nunca o do duelo que ja acabou)
    if did == "" or did == CO.dlUltDid or st > 1 then return end
    D.did = did
  end
  local A = D.O
  D.O = { st = st, venc = tonumber(f[3]) or -9, cena = f[4], x = tonumber(f[5]), y = tonumber(f[6]),
          z = tonumber(f[7]), giro = tonumber(f[8]), vida = tonumber(f[9]), golpe = tonumber(f[10]),
          dir = tonumber(f[11]), def = tonumber(f[12]), ddir = tonumber(f[13]), w0 = tonumber(f[14]),
          w1 = tonumber(f[15]), eq = f[16], hab = f[17], nome = f[18], face = f[19], sexo = tonumber(f[20]),
          t = agora, vx = 0, vy = 0 }
  -- v97: velocidade (m/s) pelas duas ultimas mensagens: o boneco mira um pouco a frente (o atraso da rede)
  -- v99: pelo relogio de quem mandou (a hora de chegada varia muito: a velocidade saia aos trancos) e suavizada
  local O = D.O
  -- v100: campo 21 = contador:hora de quem mandou (ms):vez (a vez muda quando a missao dele foi reaberta)
  local tsTxt, gerTxt = tostring(f[21] or ""):match("^%d+:(%d+):?(%d*)$")
  O.ts, O.ger = tonumber(tsTxt or ""), tonumber(gerTxt or "") or 0
  if O.ts and A and A.ts and O.ts <= A.ts then
    O.ts = A.ts + 1                                  -- duas no mesmo ms (fim forcado): a posicao vale como a anterior
  elseif O.ts then
    -- v100: relogio dele -> o meu: o menor (chegada - hora dele) da janela de 3 s (= a mensagem mais rapida)
    local s = agora - O.ts
    if not D.off or s < D.off then D.off = s end
    D.offJan = math.min(D.offJan or s, s)
    if agora - (D.offJanT or 0) >= 3000 then D.off, D.offJan, D.offJanT = D.offJan, nil, agora end
    if A and A.ts then
      local dt = math.min(500, O.ts - A.ts)
      D.dtMed = D.dtMed and (0.9 * D.dtMed + 0.1 * dt) or dt
    end
  else
    O.ts = agora - (D.off or 0)
  end
  O.buf = CO.dl_amostra(A and A.buf, O)
  if D.batalha and f[22] then
    -- v98: os soldados dele (agente dele -> estado)
    O.tr = {}
    local At = A and A.tr
    for reg in f[22]:gmatch("[^/]+") do
      local v = {}
      for x in reg:gmatch("[^:]+") do v[#v + 1] = tonumber(x) end
      if #v >= 12 and v[1] and v[2] and v[3] and v[4] then
        local S = { tr = v[2], x = v[3] / 10, y = v[4] / 10, z = (v[5] or 0) / 10, giro = v[6], vida = v[7],
                    golpe = v[8], dir = v[9], ddir = v[9], def = v[10], w0 = v[11], cav = v[12], t = agora,
                    ts = O.ts, lado = (v[13] == 2) and 2 or nil,    -- v106: lado 2 = soldado do NPC
                    ent = v[14] }                                   -- v120: torneio: ponto de entrada do lutador
        local B = At and At[v[1]]
        S.buf = CO.dl_amostra((B and O.ger == (A.ger or 0)) and B.buf or nil, S)
        O.tr[v[1]] = S
      end
    end
    local a, r, k = tostring(f[23] or ""):match("(%-?%d+)/(%-?%d+)/(%-?%d+)")
    O.vivos, O.res, O.ko = tonumber(a) or 0, tonumber(r) or 0, tonumber(k) or 0
    O.mortos = tostring(f[24] or ""):gsub("[^%d%.,]", "")
    O.feridos = tostring(f[25] or ""):gsub("[^%d%.,]", "")
    O.fuga, O.terreno = f[26] or "", f[27] or ""
  end
  if D.batalha then O.tirosTxt = f[28] or "" else O.tirosTxt = f[22] or "" end
  if D.conj and f[29] and f[29] ~= "" then
    -- v106: o NPC no PC do outro (dono): vivos/reserva/acabou, mortos e feridos
    local a, r, k = tostring(f[29]):match("(%-?%d+)/(%-?%d+)/(%-?%d+)")
    O.npcVivos, O.npcRes, O.npcAcabou = tonumber(a) or 0, tonumber(r) or 0, (k == "1")
    O.npcM = tostring(f[30] or ""):gsub("[^%d%.,]", "")
    O.npcF = tostring(f[31] or ""):gsub("[^%d%.,]", "")
  end
  if D.batalha then
    -- v107: quem matou os dele (para dar a morte e o XP a mesma pessoa aqui)
    O.mortes = {}
    for k, c in tostring(f[32] or ""):gmatch("([%wj]+)=([%w]*)") do O.mortes[k] = c end
    O.montado = tonumber(f[34] or "")                -- v116: nil = versao antiga (nao mexe)
    O.aliM, O.aliF = tostring(f[35] or ""):match("^([%d%.,]*)/([%d%.,]*)$")          -- v129
  end
  local okG, errG = pcall(CO.bl_golpes_aplicar, (D.batalha and f[33] or f[23]) or "")   -- v115b / v116 (duelo)
  if not okG and not D.golpeErro then D.golpeErro = true; CO.dl_log("batalha: erro ao aplicar golpes: " .. tostring(errG)) end
  D.nRec = (D.nRec or 0) + 1
  if D.ultT then D.gapMax = math.max(D.gapMax or 0, agora - D.ultT) end
  D.ultT = agora
end

-- (mapa, depois do salvamento de seguranca) o PC2 espera a cena do host; os dois abrem o menu que entra na arena
function CO.dl_mapa(b, agora)
  local D = CO.dl
  if not D then CO.batalha, CO.saindo = nil, false; return end
  CO.dl_enviar(false)
  if b.papel ~= "host" then
    CO.dl_receber(agora)
    if not (D.O and D.O.cena and D.O.cena ~= "") then
      if agora - D.t0 > 30000 then
        log("batalha: o host nao mandou a cena em 30 s; cancelado")
        pcall(game.display_message, D.batalha
          and TR("A batalha nao comecou (sem resposta do outro jogador).",
                 "The battle did not start (no answer from the other player).",
      "Sava\197\159 ba\197\159lamad\196\177 (di\196\159er oyuncudan cevap yok).")
          or TR("O duelo nao comecou (sem resposta do outro jogador).",
                "The duel did not start (no answer from the other player).",
      "D\195\188ello ba\197\159lamad\196\177 (di\196\159er oyuncudan cevap yok)."), 0xFFAA33)
        CO.dl_volta(b)
      end
      return
    end
    D.cena = D.O.cena
  end
  if not b.salvo then
    b.salvo = true
    if b.papel == "host" then
      autosave()
    else
      pcall(CO.pc2_salvar)
      if perfilEstado == "aplicado" and CO.e2 == "aplicado" then pcall(salvar_perfil) end
    end
  end
  D.C = CO.dl_cena_ler(D.cena)
  local scn = CO.id("ID_scenes.py", "scn_" .. tostring(D.C.nome))
  if not scn then
    log("batalha: cena desconhecida: " .. tostring(D.cena))
    CO.dl_volta(b)
    return
  end
  b.scn, b.fase = scn, "local"
  log("batalha: entrando na " .. (D.batalha and "batalha" or "arena") .. " (" .. D.cena .. "); o mundo fica na memoria")
  local m = CO.menu("menu_coop_ir_batalha")
  if m then pcall(game.jump_to_menu, m) end
end

-- (opcao do menu "Carregando batalha...") reg0 = 1: abrir a cena reg1 no ponto reg2 (duelo: host 0, PC2 1;
-- batalha: host 2, PC2 3, que nao tiram o cavalo)
function coop_dl_entrar()
  game.reg0 = 0
  local b, D = CO.batalha, CO.dl
  if not (b and b.loc and b.fase == "local" and D and b.scn) then return end
  local ok, hp = pcall(game.store_troop_health, 0, game.const.trp_player, 0)
  D.vidaAntes = D.vidaAntes or (ok and co_num(hp)) or nil   -- v100: reaberta = guarda a vida de antes da primeira
  b.fase = "missao"
  local ent = (b.papel == "host") and 0 or 1
  if D.batalha then
    ent = (b.papel == "host") and 2 or 3
    -- v106: cerco (todas as etapas): a pe, como no jogo base (pontos 0/1 tiram o cavalo)
    if D.conj and PVP.CERCO[D.conj.modo] then ent = (b.papel == "host") and 0 or 1 end
    local C = D.C or {}
    if C.semente and C.semente > 0 then
      pcall(game.scene_set_terrain_seed, b.scn, C.semente)
      pcall(game.scene_set_river_seed, b.scn, C.semente)
      pcall(game.scene_set_flora_seed, b.scn, C.semente)
    end
    -- o PC2 vai (so durante a batalha) para o ponto do mapa do host: o terreno sai igual
    if b.papel ~= "host" and C.mx and C.my then
      local mp = game.const.p_main_party
      if not D.mapaAntes and pcall(game.party_get_position, 0, mp) then   -- v100: reaberta = guarda o ponto original
        D.mapaAntes = { x = game.pos0.o.x, y = game.pos0.o.y }
      end
      pcall(game.party_set_position, mp, game.pos.new({ o = vector3.new({ x = C.mx, y = C.my, z = 0 }) }))
    end
    D.cota = ((b.papel == "host") and C.c0 or C.c1) or 1
    D.cotaN = C.c2 or 0                              -- v106: soldados do NPC em campo (no PC do dono)
    D.tam = C.tam or 150
  end
  game.reg0, game.reg1, game.reg2 = 1, b.scn, ent
end

-- o duelo/batalha acabou (ou nem comecou): de volta ao mundo, sem carregar nada
function CO.dl_volta(b)
  local D = CO.dl
  if D and D.vidaAntes then pcall(game.troop_set_health, game.const.trp_player, D.vidaAntes) end
  if D and D.mapaAntes then
    pcall(game.party_set_position, game.const.p_main_party,
          game.pos.new({ o = vector3.new({ x = D.mapaAntes.x, y = D.mapaAntes.y, z = 0 }) }))
  end
  if D and D.did then CO.dlUltDid = D.did end
  escrever(CO.DL_OUT, "")
  CO.dl = nil
  CO.batalha, CO.saindo = nil, false
  CO.pvpHostFeito = false                            -- o host le o resultado (aplica e manda ao PC2)
  CO.pvpMundoT = getTime()
  CO.livreAte = getTime() + 20000                    -- v92: estado velho do outro jogador nao me prende
  game.reg0 = 0
  log("batalha: " .. ((D and D.batalha) and "batalha" or "duelo") .. " na mesma janela acabou; de volta ao mundo")
end

-- v100: a missao fechou sozinha (estou no mapa com a batalha/duelo em andamento). Reabre UMA vez se nada aconteceu
-- ainda (sem fim, menos de 60 s, nenhuma baixa); senao volta ao mundo como sempre
function CO.dl_reentrar(b)
  local D = CO.dl
  local agora = getTime()
  local baixas = 0
  if D and D.baixas then
    for _, n in pairs(D.baixas.m) do baixas = baixas + n end
    for _, n in pairs(D.baixas.f) do baixas = baixas + n end
  end
  if not D or D.sairT or b.fase == "fim" or b.reentrou or agora - (D.entrouT or agora) > 60000 or baixas > 0 then
    log("batalha: a missao fechou e o jogo voltou ao mapa; de volta ao mundo")
    return CO.dl_volta(b)
  end
  b.reentrou = true
  D.ger = (D.ger or 0) + 1                           -- o outro PC refaz os bonecos dos meus soldados (agentes novos)
  log(string.format("batalha: a missao fechou sozinha depois de %.1f s; abrindo de novo",
      (agora - (D.entrouT or agora)) / 1000))
  D.st, D.eu, D.bon, D.bonKo, D.caiu, D.ko, D.iniciou, D.ini, D.entrouT = 0, nil, nil, nil, nil, nil, nil, nil, nil
  D.bA, D.bD, D.bW0, D.bW1, D.bVida, D.bT, D.ip, D.ultTick = nil, nil, nil, nil, nil, nil, nil, nil
  if D.batalha then
    D.meus, D.bons, D.bonDe, D.bonCav, D.matar, D.mortosK, D.mortes = {}, {}, {}, {}, {}, {}, {}
    D.reserva, D.fila, D.cont, D.trTxt, D.nVivos, D.trT = CO.bl_reserva(), {}, 0, "", 0, nil
    D.ordAli = nil
    D.ondas = nil                                    -- v108: as ondas do cerco recomecam
    if D.donoNpc then
      D.npcRes, D.npcFila, D.npcMeus, D.npcBaixas, D.contN = CO.bl_lista_npc(D.conj.ntp), {}, {}, { m = {}, f = {} }, 0
    end
  end
  CO.dl_enviar(true)
  b.fase, b.reabreT = "local", agora
  local m = CO.menu("menu_coop_ir_batalha")
  if m then pcall(game.jump_to_menu, m) end
end

-- ---------- dentro da arena (missao coop_duelo_local) ----------
function coop_dl_antes()
  -- v115: duelo e batalha: os dois times sao inimigos. Com os times neutros (0) do duelo, o golpe do boneco nao tirava
  -- vida e os dois pareciam do mesmo time (relato de jogador). O boneco que ataca sozinho nao fere: coop_dl_golpe so
  -- deixa valer o golpe dele ate CO.BL_GOLPE depois de um ataque de verdade do outro jogador
  pcall(game.team_set_relation, 0, 1, -1)
  pcall(game.team_set_relation, 1, 0, -1)
  -- v115b: time 2 = aliados (o outro jogador e o NPC do meu lado na batalha conjunta)
  pcall(game.team_set_relation, 0, 2, 1)
  pcall(game.team_set_relation, 2, 0, 1)
  pcall(game.team_set_relation, 1, 2, -1)
  pcall(game.team_set_relation, 2, 1, -1)
end

function coop_dl_comecou()
  local D = CO.dl
  if not D then return end
  -- v99: o boneco pode ter nascido antes deste gatilho; nao esquece dele (senao procurava de novo e pegava o cavalo)
  local okB, bAtivo = pcall(game.agent_is_active, D.bon or -1)
  if not (D.bon and D.bon >= 0 and okB and bAtivo == true) then D.bon = nil end
  D.st, D.entrouT, D.eu = 1, getTime(), nil
  D.avisoT = 0
  local okG, errG = pcall(CO.tiro_ganchos)              -- v102: tiros vao para o outro PC
  if not okG then CO.dl_log("batalha: erro nos gatilhos de tiro: " .. tostring(errG)) end
  CO.dl_enviar(true)
  CO.dl_log("batalha: entrei na " .. (D.batalha and "batalha" or "arena do duelo"))
end

-- meu personagem de verdade -> CO.dl (vai na proxima mensagem)
function CO.dl_eu_ler()
  local D = CO.dl
  local a = D.eu
  if not a or a < 0 then
    local ok, v = pcall(game.get_player_agent_no, 0)
    D.eu = ok and co_num(v) or -1
    a = D.eu
    if a < 0 then return end
  end
  if pcall(game.agent_get_position, 1, a) then
    local p = game.pos1
    D.x, D.y, D.z = p.o.x, p.o.y, p.o.z
    local okR, r = pcall(function() return p.rot:getRot() end)
    if okR and r then D.giro = r.z end
  end
  local function v(f, ...)
    local ok, x = pcall(f, 0, ...)
    return ok and co_num(x) or nil
  end
  D.vida = v(game.store_agent_hit_points, a, 0)
  D.golpe = v(game.agent_get_attack_action, a)
  D.def = v(game.agent_get_defend_action, a)
  if (D.def or 0) > 0 then D.defT = getTime() end      -- v116: para o golpe que chega do outro PC
  D.dir = v(game.agent_get_action_dir, a)
  -- v116: a cavalo ou a pe (o boneco daqui desce do cavalo quando eu desco)
  local okH, h = pcall(game.agent_get_horse, 0, a)
  D.montado = (okH and (co_num(h) or -1) >= 0) and 1 or 0
  -- v117b (teste local): montar no cavalo do boneco do outro (o que ficou quando ele desceu) baguncava os dois jogos:
  -- aquele cavalo so existe aqui e, quando ele montava de novo, o boneco ia para o cavalo em que eu estava. Agora
  -- quem monta num cavalo do outro lado (do boneco dele ou de um soldado-boneco) e desmontado na hora
  local hh = okH and co_num(h) or -1
  if hh >= 0 and CO.dl_cav_do_outro(D, hh) then
    pcall(game.agent_set_horse, a, -1)
    D.montado = 0
    if D.cavRecusado ~= hh then
      D.cavRecusado = hh
      CO.dl_log("batalha: montei no cavalo de um boneco do outro (" .. hh .. "); desmontado")
    end
  end
  D.ddir = D.dir
  D.w0 = v(game.agent_get_wielded_item, a, 0)
  D.w1 = v(game.agent_get_wielded_item, a, 1)
end

-- o cavalo h e de um boneco do outro jogador (o dele ou o de um soldado dele)? (resposta guardada por cavalo)
function CO.dl_cav_do_outro(D, h)
  -- D.bonCav e D.bons so existem (como tabelas) na batalha/duelo; na cidade o cavalo do boneco e D.cdCav
  if D.bonCav and D.bonCav[h] then return true end
  if D.cdCav and D.cdCav == h then return true end
  D.cavChk = D.cavChk or {}
  local r = D.cavChk[h]
  if r == nil then
    r = false
    if D.bons then
      for _, E in pairs(D.bons) do
        if E.cav == h then r = true; break end
      end
    end
    if D.bonCavSolto == h then r = true end
    D.cavChk[h] = r
  end
  return r
end

function CO.dl_criar_boneco(O)
  local D = CO.dl
  local T = CO.id("ID_troops.py", "trp_coop_pvp_jogador")
  if not T then log("batalha: sem trp_coop_pvp_jogador; sem boneco"); D.bon = -1; return end
  pcall(CO.dl_hab_aplicar, T, O.hab)
  if O.nome and O.nome ~= "" then pcall(game.troop_set_name, T, O.nome) end
  -- v97: sexo e rosto do outro (os dois rostos da tropa iguais = o agente nasce com esse rosto exato)
  if O.sexo == 0 or O.sexo == 1 then pcall(game.troop_set_type, T, O.sexo) end
  if O.face and O.face:match("^[%xx]+$") then
    for alt = 0, 1 do
      if not pcall(game.troop_set_face_keys, T, O.face, alt) then
        game["s" .. (PF_REG_FACE + alt)] = O.face
        pcall(game.troop_set_face_keys, T, PF_REG_FACE + alt, alt)
      end
    end
  end
  -- v98: na batalha o boneco nasce com o equipamento dele no inventario da tropa (assim vem o cavalo tambem)
  if D.batalha then
    pcall(game.troop_clear_inventory, T)
    local k, aPe = 0, D.conj and PVP.CERCO[D.conj.modo]   -- v106: no cerco ninguem tem cavalo (espaco 8)
    for it in tostring(O.eq or ""):gmatch("-?%d+") do
      local item = tonumber(it)
      if item and item >= 0 and not (aPe and k == 8) then pcall(game.troop_add_item, T, item) end
      k = k + 1
    end
    -- v107: o cavalo da batalha anterior ficava no espaco de equipamento 8 (troop_clear_inventory nao tira): no cerco
    -- o boneco nascia a cavalo e sem animacao no PC do outro
    if aPe then pcall(game.troop_set_inventory_slot, T, 8, -1) end
  else
    -- v115b: DUELO a pe. A tropa do boneco guardava o cavalo da batalha anterior no espaco 8 (no teste o boneco
    -- nasceu montado no duelo e o movimento dele saiu dessincronizado)
    pcall(game.troop_set_inventory_slot, T, 8, -1)
  end
  -- v97: so um boneco (no teste apareceram dois do PC2 no PC1): se ja existe um agente dessa tropa, usa ele
  local existente = CO.dl_agentes(T)
  if existente then
    CO.dl_log("batalha: ja havia um agente da tropa do boneco (" .. existente .. "); usando ele")
    D.bon = existente
    return
  end
  local pos = game.pos.new({ o = vector3.new({ x = O.x, y = O.y, z = O.z or 0 }) })
  pcall(function() pos:rotZ(O.giro or 0) end)
  pcall(game.set_spawn_position, pos)
  game.reg0 = -1
  CO.dlTimeNovo = CO.bl_time_local(1 - D.lado)        -- v115: a bandeira ja nasce com o time certo
  pcall(game.spawn_agent, T)
  CO.dlTimeNovo = nil
  local a = co_num(game.reg0) or -1
  if a < 0 then CO.dl_log("batalha: o boneco nao nasceu"); D.bon = -1; return end
  D.bon = a
  pcall(game.agent_set_team, a, CO.bl_time_local(1 - D.lado))   -- v106: aliado (time 0) na conjunta lado a lado
  local i = 0
  for it in tostring(O.eq or ""):gmatch("-?%d+") do
    local item = tonumber(it)
    if i <= 7 and item and item >= 0 then            -- espaco 8 (cavalo): duelo a pe
      if i <= 3 then pcall(game.agent_equip_item, a, item, i + 1) else pcall(game.agent_equip_item, a, item) end
    end
    i = i + 1
  end
  pcall(game.agent_ai_set_aggressiveness, a, 0)
  pcall(game.agent_set_no_death_knock_down_only, a, 1)
  if D.batalha then
    local okH, h = pcall(game.agent_get_horse, 0, a)
    h = okH and co_num(h) or -1
    if h >= 0 and D.conj and PVP.CERCO[D.conj.modo] then
      -- v107: cerco a pe: se ainda assim nasceu montado, desmonta na hora (como os soldados)
      pcall(game.agent_set_horse, a, -1)
      if not pcall(game.remove_agent, h) then pcall(game.agent_fade_out, h) end
      CO.dl_log("batalha: boneco nasceu a cavalo no cerco; desmontado")
      h = -1
    end
    if h >= 0 then D.bonCav[h] = true end
  else
    local okH, h = pcall(game.agent_get_horse, 0, a)   -- v115b: duelo: se ainda assim nasceu montado, desmonta
    h = okH and co_num(h) or -1
    if h >= 0 then
      pcall(game.agent_set_horse, a, -1)
      if not pcall(game.remove_agent, h) then pcall(game.agent_fade_out, h) end
      CO.dl_log("batalha: boneco nasceu a cavalo no duelo; desmontado")
    end
    if D.eu and D.eu >= 0 then pcall(game.agent_set_look_target_agent, a, D.eu) end
  end
  D.bA, D.bD, D.bW0, D.bW1, D.bVida, D.bT = nil, nil, nil, nil, nil, nil
  CO.dl_log("batalha: boneco de " .. tostring(O.nome) .. " criado (agente " .. a .. ", sexo " .. tostring(O.sexo) ..
            ", rosto " .. ((O.face and O.face ~= "") and "copiado" or "padrao") .. ")")
  D.listarT = getTime() + 3000
end

-- v97: agentes da missao (para o log); devolve um agente vivo da tropa T que nao seja eu, se houver
function CO.dl_agentes(T, anotar)
  local D = CO.dl
  local achou, L = nil, {}
  pcall(function()
    for a in game.agentsIt() do
      local okT, tr = pcall(game.agent_get_troop_id, 0, a)
      tr = okT and co_num(tr)
      if anotar then L[#L + 1] = a .. ":" .. tostring(tr) end
      if T and tr == T and a ~= D.eu then
        -- v99: o cavalo do boneco tambem diz a tropa do cavaleiro; boneco = cavalo -> animacao de gente nele = crash
        local okV, vivo = pcall(game.agent_is_alive, a)
        local okH, humano = pcall(game.agent_is_human, a)
        if okV and vivo == true and okH and humano == true then achou = achou or a end
      end
    end
  end)
  if anotar then CO.dl_log("batalha: agentes na arena (agente:tropa): " .. table.concat(L, " ") .. " | eu " ..
                           tostring(D.eu) .. ", boneco " .. tostring(D.bon)) end
  return achou
end

-- v97: log do duelo tambem num arquivo proprio (lua\coop_duelo_log.txt): o rgl_log do jogo so e gravado quando ele
-- fecha, e a copia de batalha (v95) gravava por cima
function CO.dl_log(m)
  log(m)
  local D = CO.dl
  if not D then return end
  D.linhas = D.linhas or {}
  D.linhas[#D.linhas + 1] = string.format("[%.1f s] ", (getTime() - (D.t0 or 0)) / 1000) .. m
  if #D.linhas > 400 then table.remove(D.linhas, 1) end
  escrever("coop_duelo_log.txt", table.concat(D.linhas, "\r\n") .. "\r\n")
end

-- v98: o boneco p vai para onde S diz (E guarda o estado do boneco). lim = distancia (m) que vira teleporte
function CO.dl_mover(p, S, E, lim)
  -- v100: substituida por CO.dl_seguir (interpolacao a cada quadro)
  return CO.dl_seguir(p, S, E)
end

-- v100: guarda a posicao S (hora dele S.ts) na lista buf (ultimo 1 s). Salto grande (reaberta, teleporte) = lista nova
function CO.dl_amostra(buf, S)
  buf = buf or {}
  if not (S.x and S.y and S.ts) then return buf end
  local u = buf[#buf]
  if u then
    local d2 = (S.x - u.x) ^ 2 + (S.y - u.y) ^ 2
    local dt = math.max(0.001, (S.ts - u.t) / 1000)
    if d2 > 64 and d2 > (20 * dt) ^ 2 then buf = {}; u = nil end
  end
  buf[#buf + 1] = { t = S.ts, x = S.x, y = S.y, z = S.z, g = S.giro or (u and u.g) or 0 }
  while #buf > 40 or (#buf > 2 and buf[2].t < S.ts - 1000) do table.remove(buf, 1) end
  return buf
end

function CO.dl_ang(a, b, f)                            -- angulo de a ate b (graus, pelo lado mais curto)
  local d = ((b - a + 540) % 360) - 180
  return a + d * f
end

-- v100: onde ele estava na hora R (relogio dele): entre duas posicoes; depois da ultima, segue em frente ate 0,25 s
function CO.dl_interp(buf, R)
  local n = buf and #buf or 0
  if n == 0 then return nil end
  local function vel(a, b)
    local dt = (b.t - a.t) / 1000
    if dt <= 0 then return 0, 0 end
    local vx, vy = (b.x - a.x) / dt, (b.y - a.y) / dt
    local v = math.sqrt(vx * vx + vy * vy)
    if v > 15 then vx, vy = vx * 15 / v, vy * 15 / v end
    return vx, vy
  end
  if n == 1 then local a = buf[1]; return a.x, a.y, a.z, a.g, 0, 0 end
  if R >= buf[n].t then
    local a, b = buf[n - 1], buf[n]
    local vx, vy = vel(a, b)
    local ex = math.min(R - b.t, 250) / 1000
    return b.x + vx * ex, b.y + vy * ex, b.z, b.g, vx, vy
  end
  if R <= buf[1].t then
    local vx, vy = vel(buf[1], buf[2])
    return buf[1].x, buf[1].y, buf[1].z, buf[1].g, vx, vy
  end
  for i = n - 1, 1, -1 do
    local a, b = buf[i], buf[i + 1]
    if a.t <= R then
      local f = (b.t > a.t) and ((R - a.t) / (b.t - a.t)) or 1
      local z = (a.z and b.z) and (a.z + (b.z - a.z) * f) or (b.z or a.z)
      local vx, vy = vel(a, b)
      return a.x + (b.x - a.x) * f, a.y + (b.y - a.y) * f, z, CO.dl_ang(a.g, b.g, f), vx, vy
    end
  end
end

-- v100: atraso do boneco (ms): o dobro do intervalo entre as mensagens dele + folga (90 a 260)
function CO.dl_atraso()
  local D = CO.dl
  local base = D.dtMed or (D.batalha and CO.BL_ENVIO or CO.DL_ENVIO)
  return math.max(90, math.min(260, base * 2 + 40))
end

-- v100: a cada quadro o boneco p fica EXATAMENTE onde o outro estava ha pouco (lugar e giro; no cavalo, o cavalo).
-- A IA so anda junto para as pernas mexerem (destino a frente na velocidade dele); andando de costas/de lado ela
-- nao vira: o destino e o proprio lugar (antes ela dava meia-volta e o boneco ficava "de costas")
CO.DL_CAV_ANDA = false            -- v120l: false = cavalo do boneco posto no lugar a cada quadro (como na v120i)
CO.DL_CAV_TELE = 3.0             -- m: boneco montado longe assim do ponto certo por CO.DL_CAV_TEMPO e posto no lugar
CO.DL_CAV_TEMPO = 1500            -- v120k: ms longe antes de por no lugar (antes era na hora = teleportava sem parar)
CO.DL_CAV_LONGE = 10.0            -- v120k: m: longe assim vai para o lugar na hora (reaberta, queda, bug de rede)
function CO.dl_seguir(p, S, E, cav)
  local D = CO.dl
  if not (S and S.buf) then return end
  local agora = getTime()
  local R = agora - (D.off or 0) - CO.dl_atraso()
  local x, y, z, g, vx, vy = CO.dl_interp(S.buf, R)
  if not x then return end
  local quem = p
  if cav and cav >= 0 then
    local okV, vivo = pcall(game.agent_is_alive, cav)
    if okV and vivo == true then quem = cav end
  end
  if not pcall(game.agent_get_position, 2, quem) then return end
  local cur = game.pos2
  local err = math.sqrt((cur.o.x - x) ^ 2 + (cur.o.y - y) ^ 2)
  D.errSoma, D.errN = (D.errSoma or 0) + err, (D.errN or 0) + 1
  if err > 1.5 then D.nTele = (D.nTele or 0) + 1 end
  -- altura: a do chao daqui (o agente fica no chao); so num salto usa a dele
  local zz = (err < 2 or not z) and cur.o.z or z
  E.svx = 0.7 * (E.svx or vx) + 0.3 * vx
  E.svy = 0.7 * (E.svy or vy) + 0.3 * vy
  -- v120j (teste 20/12): no PC de quem entrou no torneio os cavalos dos bonecos DESLIZAVAM: o cavalo era posto no lugar
  -- a cada quadro (agent_set_position zera a velocidade dele e as patas nao andam). Montado: o cavalo anda de verdade
  -- (destino a frente do ponto, velocidade para alcancar) e so e posto no lugar se ficar longe (CO.DL_CAV_TELE)
  -- v120l (teste 20/12, pedido do usuario): o cavalo andando de verdade (v120j/v120k) teleportava muito mais que o
  -- deslizar da v120i e atrapalhava a luta. Desligado: o cavalo volta a ser posto no lugar a cada quadro (v120i)
  if quem ~= p and CO.DL_CAV_ANDA then
    -- v120k (teste 20/12, Khudan: todos a cavalo): o cavalo nao alcanca o ponto na hora (acelera e vira devagar) e
    -- com 3 m ja era posto no lugar = as tropas "teleportavam" sem parar (1900 correcoes em 5 s). Agora: atrasado, o
    -- cavalo corre mais (fator de velocidade e destino mais a frente); so vai para o lugar se ficar longe por
    -- CO.DL_CAV_TEMPO ou muito longe (CO.DL_CAV_LONGE), e no maximo 1 vez a cada 2 s
    if err > CO.DL_CAV_TELE then E.longeT = E.longeT or agora else E.longeT = nil end
    local tele = err > CO.DL_CAV_LONGE or (E.longeT and agora - E.longeT >= CO.DL_CAV_TEMPO)
    if tele and agora - (E.teleT or -1e9) >= 2000 then
      E.teleT, E.longeT = agora, nil
      D.nCavTele = (D.nCavTele or 0) + 1
      local alvo = game.pos.new({ o = vector3.new({ x = x, y = y, z = zz }) })
      pcall(function() alvo:rotZ(g or 0) end)
      pcall(game.agent_set_position, quem, alvo)
    end
    if agora - (E.scrT or -1e9) < 100 then return end
    E.scrT = agora
    local v = math.sqrt(E.svx * E.svx + E.svy * E.svy)
    local dx, dy = x, y
    if v > 0.8 then
      local lead = math.max(4, v * 0.6) + math.min(err, 6) * 0.5
      dx, dy = x + E.svx / v * lead, y + E.svy / v * lead
    end
    local kmh = math.max(3, math.min(100, v * 3.6 + err * 8))
    -- atrasado: o cavalo dele corre ate 60% mais (100% = normal); perto do ponto volta ao normal
    local fat = math.floor(math.max(100, math.min(160, 100 + (err - 1) * 20)) / 10 + 0.5) * 10
    if fat ~= E.cavFat then
      E.cavFat = fat
      pcall(game.agent_set_horse_speed_factor, p, fat)
    end
    local dest = game.pos.new({ o = vector3.new({ x = dx, y = dy, z = zz }) })
    pcall(function() dest:rotZ(g or 0) end)
    pcall(game.agent_set_speed_limit, p, math.floor(kmh + 0.5))
    pcall(game.agent_set_speed_limit, quem, math.floor(kmh + 0.5))
    if not (game.agent_set_scripted_destination_no_attack and pcall(game.agent_set_scripted_destination_no_attack, p, dest, 1)) then
      pcall(game.agent_set_scripted_destination, p, dest, 1, 1)
    end
    E.cavMov = (E.cavMov or 0) + 1
    return
  end
  local alvo = game.pos.new({ o = vector3.new({ x = x, y = y, z = zz }) })
  pcall(function() alvo:rotZ(g or 0) end)
  pcall(game.agent_set_position, quem, alvo)
  if agora - (E.scrT or -1e9) < 120 then return end
  E.scrT = agora
  local v = math.sqrt(E.svx * E.svx + E.svy * E.svy)
  local dx, dy, kmh = x, y, 3
  if v > 0.8 then
    local rumo = math.deg(math.atan2(-E.svx, E.svy))
    if math.abs(((rumo - (g or 0) + 540) % 360) - 180) < 70 then
      dx, dy = x + E.svx / v * 3, y + E.svy / v * 3
      kmh = math.max(3, math.min(60, v * 3.6))
    end
  end
  local dest = game.pos.new({ o = vector3.new({ x = dx, y = dy, z = zz }) })
  pcall(function() dest:rotZ(g or 0) end)
  pcall(game.agent_set_speed_limit, p, math.floor(kmh + 0.5))
  -- v104: destino SEM atacar (WSE2); se nao existir, o normal
  -- v116: essa operacao tem so 3 argumentos (com 4 falhava e caia no destino normal, que deixa a IA atacar)
  if not (game.agent_set_scripted_destination_no_attack and pcall(game.agent_set_scripted_destination_no_attack, p, dest, 1)) then
    pcall(game.agent_set_scripted_destination, p, dest, 1, 1)
  end
end

-- v98: golpe, defesa, arma na mao e vida do boneco p como S diz (E guarda o que ja foi feito)
function CO.dl_acao(p, S, E)
  -- v99: so em gente (golpe/defesa num cavalo derruba o jogo: "Incorrect skeleton type")
  if E.humanoDe ~= p then
    local okH, h = pcall(game.agent_is_human, p)
    E.humanoDe, E.humano = p, (okH and h == true)
  end
  if not E.humano then return end
  -- golpe: 1 = preparando (segura), 2 = soltando; 0/7 = livre/cancelou
  local g, dir = S.golpe or 0, S.dir or 0
  if dir < 0 or dir > 3 then dir = 0 end
  -- v101: arco/besta/arremesso: mirar e segurar deixava a IA atirar sozinha (no teste o PC1 mirava e cancelava e o
  -- boneco atirava e recarregava). So o disparo de verdade (2) vira um tiro do boneco
  local dist = CO.dl_distancia(S.w0)
  if dist then
    -- v102: arco/besta: so a ANIMACAO (mirar, recarregar). O tiro de verdade vem pronto do outro PC (CO.dl_tiros)
    if g ~= E.rG then
      local ant = E.rG
      E.rG = g
      if g == 1 then
        CO.dl_anim(p, "ready", S.w0, E)
        E.atkT = getTime()
      elseif g == 5 then
        CO.dl_anim(p, "reload", S.w0, E)
      elseif (g == 0 or g == 7) and ant == 1 and getTime() - (E.tiroT or -1e9) > 600 then
        pcall(game.agent_set_attack_action, p, -2, 0)     -- desistiu de mirar
        pcall(game.agent_set_animation, p, -1, 1)
      end
    end
    E.bA = nil
  elseif g == 1 then
    if E.bA ~= "1" .. dir then pcall(game.agent_set_attack_action, p, dir, 1); E.bA = "1" .. dir; E.ordT = getTime() end
  elseif g == 2 then
    if E.bA ~= "2" then pcall(game.agent_set_attack_action, p, dir, 0); E.bA = "2"; E.ordT = getTime() end
  elseif g == 0 or g == 7 then
    if E.bA and E.bA:sub(1, 1) == "1" then pcall(game.agent_set_attack_action, p, -2, 0) end
    E.bA = nil
  end
  if not dist then E.rG = nil end
  -- defesa (renovada a cada mensagem enquanto ele defende)
  if (S.def or 0) > 0 then
    local dd = S.ddir or 3
    if dd < 0 or dd > 3 then dd = 3 end
    pcall(game.agent_set_defend_action, p, dd, 250)
    E.bD = true
  elseif E.bD then
    pcall(game.agent_set_defend_action, p, -2, 0)
    E.bD = nil
  end
  CO.dl_armas(p, S, E)
  if S.vida and S.vida ~= E.bVida then
    -- v132: levou um golpe no PC dele (os meus ja reagem aqui na hora e zeram o bVida): mostra a reacao
    if E.bVida and S.vida > 0 and S.vida <= E.bVida - 3 then
      local an = CO.id("ID_animations.py", "anim_strike_chest_front")
      if an then pcall(game.agent_set_animation, p, an, 1) end
    end
    pcall(game.agent_set_hit_points, p, math.max(1, S.vida), 0)
    E.bVida = S.vida
  end
end

-- v101: true se o item e de distancia (arco 8, besta 9, arremesso 10, pistola 16, mosquete 17)
CO.tipoItem = {}
function CO.dl_distancia(item)
  item = co_num(item)
  if not item or item < 0 then return false end
  local t = CO.tipoItem[item]
  if t == nil then
    local ok, v = pcall(game.item_get_type, 0, item)
    t = ok and co_num(v) or -1
    CO.tipoItem[item] = t
  end
  return t == 8 or t == 9 or t == 10 or t == 16 or t == 17
end

-- v101: a cada quadro: o boneco so faz o que o outro PC mandou. A IA dele (time inimigo) levantava o escudo, mirava e
-- atirava sozinha; aqui isso e cancelado (defesa sem ordem; golpe preparado sem ordem ha mais de 1,5 s)
function CO.dl_conter(p, S, E)
  if not E.humano then return end
  local agora = getTime()
  -- v104: no teste da v102 os bonecos parados miravam, trocavam de arma e defendiam sem parar: a IA queria lutar, era
  -- cancelada e comecava de novo. A v103 usou aisb_no_enemies, mas isso parava as pernas (o boneco deslizava). Agora:
  -- a IA do boneco nao enfrenta inimigos e nao troca de arma (WSE2); o andar continua pelo destino (sem atacar).
  -- v116: agent_ai_set_can_fight/can_weapon_switch NAO existem nesta versao do WSE2 (o log dizia "falhou"): a IA do
  -- boneco lutava sozinha = parado ele andava para tras, girava e se defendia. Agora o comportamento dele fica preso
  -- em "ir ate o ponto" (aisb_go_to_pos = 1; WSE2 agent_ai_set_simple_behavior): ele so anda ate o destino
  if agora - (E.sbT or -1e9) >= 1000 then
    E.sbT = agora
    local okB = pcall(game.agent_ai_set_simple_behavior, p, 1)
    if not okB and not CO.sbErroVisto then
      CO.sbErroVisto = true
      CO.dl_log("batalha: agent_ai_set_simple_behavior falhou; a IA do boneco continua ligada")
    end
  end
  if not E.bD then
    local okD, d = pcall(game.agent_get_defend_action, 0, p)
    if okD and (co_num(d) or 0) > 0 then pcall(game.agent_set_defend_action, p, -2, 0) end
  end
  if not E.bA and agora - (E.ordT or -1e9) > 1500 then
    local okA, a = pcall(game.agent_get_attack_action, 0, p)
    if okA and co_num(a) == 1 then pcall(game.agent_set_attack_action, p, -2, 0) end
  end
  -- v102: a arma na mao e a dele (a IA trocava sozinha: no teste os dois bonecos com besta E escudo levantado)
  if agora - (E.armaT or 0) >= 300 then
    E.armaT = agora
    local ok0, w0 = pcall(game.agent_get_wielded_item, 0, p, 0)
    local ok1, w1 = pcall(game.agent_get_wielded_item, 0, p, 1)
    w0, w1 = ok0 and co_num(w0) or nil, ok1 and co_num(w1) or nil
    local q0, q1 = S.w0 or -1, S.w1 or -1
    if (q0 >= 0 and w0 and w0 ~= q0) or (q1 >= 0 and w1 and w1 ~= q1) or (q1 < 0 and w1 and w1 >= 0) then
      -- v103: corrige no maximo 2 vezes para a mesma diferenca (e com 2 s entre elas): se o jogo insiste, deixa
      -- como esta. Antes corrigia a cada 0,3 s para sempre = o boneco guardava e sacava a arma sem parar
      local chave = q0 .. "/" .. q1 .. "/" .. tostring(w0) .. "/" .. tostring(w1)
      if chave ~= E.armaChave then E.armaChave, E.armaN = chave, 0 end
      if E.armaN < 2 and agora - (E.armaFixT or -1e9) >= 2000 then
        E.armaN, E.armaFixT = E.armaN + 1, agora
        E.bW0, E.bW1 = nil, nil
        CO.dl_armas(p, S, E, true)
      end
    else
      E.armaChave = nil
    end
  end
end

-- v102: poe na mao do boneco p as armas de S (w0 direita, w1 esquerda). forcar = conferido agora que esta diferente
function CO.dl_armas(p, S, E, forcar)
  local function empunhar(w, campo)
    if not (w and w >= 0 and w ~= E[campo]) then return end
    local okI, tem = pcall(game.agent_has_item_equipped, p, w)
    if okI and tem == false then pcall(game.agent_equip_item, p, w) end   -- v98: o soldado-boneco veio com outra arma
    pcall(game.agent_set_wielded_item, p, w)
    E[campo] = w
  end
  empunhar(S.w0, "bW0")
  empunhar(S.w1, "bW1")
  if forcar and (S.w1 or -1) < 0 then
    -- ele nao tem nada na esquerda (besta, arma de duas maos): o escudo do boneco vai para as costas
    local ok1, w1 = pcall(game.agent_get_wielded_item, 0, p, 1)
    w1 = ok1 and co_num(w1) or -1
    if w1 >= 0 then
      pcall(game.agent_set_wielded_item, p, w1)          -- empunhar de novo o que ja esta na mao = guardar
      local okB, w2 = pcall(game.agent_get_wielded_item, 0, p, 1)
      if okB and co_num(w2) == w1 and (S.w0 or -1) >= 0 then pcall(game.agent_set_wielded_item, p, S.w0) end
    end
  end
end

-- ---------- v102: tiros (arco, besta, arremesso) ----------
-- Quem atira: o gatilho ti_on_init_missile (-101, WSE2) dos itens de distancia anota o projetil do meu personagem ou
-- dos meus soldados; no quadro seguinte mede de onde saiu, a direcao e a velocidade, e isso vai na mensagem por 2 s.
-- O outro PC dispara o mesmo projetil do boneco (add_missile): o acerto e decidido la, como os golpes de espada.
CO.TIPOS_TIRO = { [5] = true, [6] = true, [8] = true, [9] = true, [10] = true, [16] = true, [17] = true, [18] = true }
function CO.tiro_ganchos()
  if CO.tiroGancho then return end
  CO.tiroGancho = true
  if not game.addItemTrigger then log("batalha: sem game.addItemTrigger; tiros nao vao para o outro PC"); return end
  local n, falhas = 0, 0
  local fim = CO.id("ID_items.py", "itm_ccoop_new_items_end") or 3000
  for item = 0, fim do
    local ok, t = pcall(game.item_get_type, 0, item)
    if not ok then
      falhas = falhas + 1
      if falhas > 20 then break end
    else
      falhas = 0
      if CO.TIPOS_TIRO[co_num(t) or -1] and pcall(game.addItemTrigger, item, -101, CO.tiro_cb) then n = n + 1 end
    end
  end
  log("batalha: gatilho de tiro em " .. n .. " item(ns) de distancia")
end

function CO.tiro_cb()
  local D = CO.dl
  if not D or D.sairT or (D.st or 0) ~= 1 then return end
  local function p(i)
    local ok, v = pcall(game.store_trigger_param, 0, i)
    return ok and co_num(v) or nil
  end
  local a = p(1)
  local quem
  if a and D.eu and a == D.eu then quem = -1 elseif a and D.meus and D.meus[a] then quem = a
  elseif a and D.tn and D.npcMeus and D.npcMeus[a] then quem = a      -- v120: torneio: arqueiros NPC do dono
  else return end
  local no = p(6)
  if not no then return end
  local agora = getTime()
  if D.tiroUlt == no and agora - (D.tiroUltT or 0) < 100 then return end   -- launcher e projetil: o mesmo tiro
  D.tiroUlt, D.tiroUltT = no, agora
  local T = { quem = quem, l = p(2) or -1, lm = p(3) or 0, m = p(4) or -1, mm = p(5) or 0, no = no, t0 = agora }
  if pcall(game.missile_get_path_point_position, 2, 0, no) then
    local q = game.pos2
    T.x, T.y, T.z = q.o.x, q.o.y, q.o.z
    if pcall(game.missile_get_path_point_position, 2, 4, no) then
      local r = game.pos2
      T.dx, T.dy, T.dz = r.o.x - q.o.x, r.o.y - q.o.y, r.o.z - q.o.z
    end
  end
  D.tirosPend = D.tirosPend or {}
  D.tirosPend[#D.tirosPend + 1] = T
end

-- (quem atira, a cada quadro) mede os projeteis anotados e poe na lista que vai na mensagem
function CO.dl_tiros_medir(agora)
  local D = CO.dl
  local P = D.tirosPend
  if not P or #P == 0 then return end
  local resto = {}
  for _, T in ipairs(P) do
    if agora > T.t0 or agora - T.t0 > 200 then
      local v
      if T.x and pcall(game.missile_get_cur_position, 2, T.no) then
        local c = game.pos2
        local dt = (agora - T.t0) / 1000
        local d = math.sqrt((c.o.x - T.x) ^ 2 + (c.o.y - T.y) ^ 2 + (c.o.z - T.z) ^ 2)
        if dt > 0.004 and d > 0.05 then
          v = d / dt
          if not T.dx then T.dx, T.dy, T.dz = c.o.x - T.x, c.o.y - T.y, c.o.z - T.z end
        end
      end
      if not v or v < 5 or v > 200 then
        local okS, s = pcall(game.item_get_missile_speed, 0, T.l)
        v = (okS and co_num(s) and co_num(s) > 0) and co_num(s) or 50
      end
      if T.x and T.dx then
        local n = math.sqrt(T.dx ^ 2 + T.dy ^ 2 + T.dz ^ 2)
        if n > 0.0001 then
          D.tiroSeq = (D.tiroSeq or 0) + 1
          D.tiros = D.tiros or {}
          D.tiros[#D.tiros + 1] = { t = agora, txt = string.format("%d:%d:%d:%d:%d:%d:%d:%d:%d:%d:%d:%d:%d",
            D.tiroSeq, T.quem, T.l, T.lm, T.m, T.mm, math.floor(T.x * 100 + 0.5), math.floor(T.y * 100 + 0.5),
            math.floor(T.z * 100 + 0.5), math.floor(T.dx / n * 1000 + 0.5), math.floor(T.dy / n * 1000 + 0.5),
            math.floor(T.dz / n * 1000 + 0.5), math.floor(v * 10 + 0.5)) }
          D.nTiros = (D.nTiros or 0) + 1
        end
      end
    else
      resto[#resto + 1] = T
    end
  end
  D.tirosPend = resto
end

-- texto dos meus tiros dos ultimos 2 s (vai em toda mensagem: uma mensagem perdida nao perde o tiro)
function CO.dl_tiros_txt(agora)
  local D = CO.dl
  local L, novos = {}, {}
  for _, T in ipairs(D.tiros or {}) do
    if agora - T.t <= 2000 then novos[#novos + 1] = T; L[#L + 1] = T.txt end
  end
  D.tiros = novos
  return table.concat(L, "/")
end

-- (o outro PC) dispara do boneco os tiros novos
function CO.dl_disparar(agora)
  local D = CO.dl
  local O = D.O
  if not (O and O.tirosTxt and O.tirosTxt ~= "" and O.tirosTxt ~= D.tirosVistoTxt) then return end
  D.tirosVistoTxt = O.tirosTxt
  for reg in O.tirosTxt:gmatch("[^/]+") do
    local v = {}
    for x in reg:gmatch("[^:]+") do v[#v + 1] = tonumber(x) end
    if #v >= 13 and v[1] > (D.tiroVisto or 0) then
      D.tiroVisto = v[1]
      local p, E
      if v[2] == -1 then
        p, E = D.bon, D
      elseif D.bons and D.bons[v[2]] then
        E = D.bons[v[2]]
        p = E.a
      end
      local okV, vivo = pcall(game.agent_is_alive, p or -1)
      if p and p >= 0 and okV and vivo == true and not (v[2] == -1 and D.bonKo) then
        local dx, dy, dz = v[10] / 1000, v[11] / 1000, v[12] / 1000
        local pos = game.pos.new({ o = vector3.new({ x = v[7] / 100, y = v[8] / 100, z = v[9] / 100 }) })
        local yaw = math.deg(math.atan2(-dx, dy))
        local pitch = math.deg(math.asin(math.max(-1, math.min(1, dz))))
        pcall(function() pos:rotZ(yaw); pos:rotX(pitch) end)
        pcall(game.set_fixed_point_multiplier, 100)
        local ok = pcall(game.add_missile, p, pos, math.floor(v[13] * 10 + 0.5), v[3], v[4], v[5], v[6])
        E.atkT, E.tiroT = agora, agora
        CO.dl_anim(p, "release", v[3], E)
        D.nDisp = (D.nDisp or 0) + 1
        if not ok and not D.tiroErroVisto then D.tiroErroVisto = true; CO.dl_log("batalha: add_missile falhou") end
      end
    end
  end
end

-- v102: animacao de arco/besta no boneco (parte de cima do corpo): fase = "ready", "release" ou "reload"
CO.ANIM_ARMA = { [8] = "bow", [9] = "crossbow", [10] = "javelin", [16] = "pistol", [17] = "musket" }
function CO.dl_anim(p, fase, arma, E)
  CO.dl_distancia(arma)
  local base = CO.ANIM_ARMA[CO.tipoItem[co_num(arma) or -1] or -1]
  if not base then return end
  if fase == "reload" and base ~= "crossbow" and base ~= "pistol" and base ~= "musket" then return end
  local nome = fase .. "_" .. base
  if base == "bow" and fase ~= "reload" and E and ((E.cav and E.cav >= 0) or (E.bonH and E.bonH >= 0)) then
    nome = nome .. "_mounted"
  end
  local id = CO.id("ID_animations.py", "anim_" .. nome)
  if id then pcall(game.agent_set_animation, p, id, 1) end
end

-- o boneco repete a ultima mensagem do outro
function CO.dl_boneco()
  local D = CO.dl
  local O = D.O
  if not O or O.st < 1 then return end
  if not D.bon then
    if D.tn then return end                          -- v120: torneio: o boneco e o visitante (CO.tn_agentes)
    if O.x and O.st == 1 then CO.dl_criar_boneco(O) end
    return
  end
  local p = D.bon
  if p < 0 then return end
  local okA, ativo = pcall(game.agent_is_active, p)
  if not (okA and ativo == true) or D.bonKo then return end
  if D.bT ~= O.t then                                -- mensagem nova: golpe, defesa, arma, vida
    D.bT = O.t
    if D.batalha and (O.ko or 0) == 1 then           -- v98: ele caiu na batalha (o PC dele disse)
      D.bonKo = true
      CO.bl_matar(p, O.mortes and O.mortes.j)
      return
    end
    local okH, h = pcall(game.agent_get_horse, 0, p)
    D.bonH = okH and co_num(h) or -1
    -- v116: ele desceu do cavalo: o boneco desce. v116c: o cavalo FICA no campo, vivo e sem cavaleiro (antes ele
    -- sumia e, no teste, quando o outro montou de novo o boneco continuava a pe); montou de novo -> o boneco monta
    if O.montado == 0 and D.bonH >= 0 then
      local cav = D.bonH
      local okS = pcall(game.agent_set_horse, p, -1)
      local okH2, h2 = pcall(game.agent_get_horse, 0, p)
      D.bonH = okH2 and co_num(h2) or -1
      if D.bonH < 0 then
        D.bonCavSolto = cav
        if D.bonCav then D.bonCav[cav] = true end            -- golpes nele continuam valendo 0 aqui
        CO.dl_log("batalha: " .. tostring(O.nome) .. " desceu do cavalo; o boneco desceu e o cavalo ficou")
      elseif not D.desmontarAvisado then
        D.desmontarAvisado = true
        CO.dl_log("batalha: " .. tostring(O.nome) .. " desceu do cavalo, mas o boneco nao desceu (agent_set_horse " .. (okS and "ok" or "falhou") .. ")")
      end
    elseif O.montado == 1 and D.bonH < 0 and D.bonCavSolto and getTime() - (D.montarT or -1e9) > 1000 then
      D.montarT = getTime()
      local cav = D.bonCavSolto
      local okV, vivoC = pcall(game.agent_is_alive, cav)
      if okV and vivoC == true then
        -- o cavalo vem ate o boneco (o dele estava do lado dele quando montou) e o boneco monta
        if pcall(game.agent_get_position, 2, p) then pcall(game.agent_set_position, cav, 2) end
        pcall(game.agent_set_horse, p, cav)
        local okH3, h3 = pcall(game.agent_get_horse, 0, p)
        D.bonH = okH3 and co_num(h3) or -1
        CO.dl_log("batalha: " .. tostring(O.nome) .. " montou de novo; o boneco " .. ((D.bonH >= 0) and "montou" or "NAO montou"))
        if D.bonH >= 0 then D.bonCavSolto = nil end
      else
        D.bonCavSolto = nil                                   -- o cavalo dele morreu aqui: fica a pe
      end
    end
    CO.dl_acao(p, O, D)
    if O.golpe == 1 or O.golpe == 2 then D.atkT = getTime() end
  end
  local okV, vivo = pcall(game.agent_is_alive, p)
  if okV and vivo == true then                       -- v100: a cada quadro
    CO.dl_seguir(p, O, D, D.bonH)
    CO.dl_conter(p, O, D)
  end
end

-- ---------- v98: batalha (tropas) ----------
-- altura do chao em (x, y), pelo registrador de posicao 5 (nil se nao der)
function CO.bl_chao(x, y, padrao)
  pcall(game.set_fixed_point_multiplier, 100)
  if pcall(game.entry_point_get_position, 5, 0) then
    pcall(game.position_set_x, 5, math.floor(x * 100 + 0.5))
    pcall(game.position_set_y, 5, math.floor(y * 100 + 0.5))
    if pcall(game.position_set_z_to_ground_level, 5) then
      local p = game.pos5
      if p and p.o and p.o.z then return p.o.z end
    end
  end
  return padrao
end

function CO.bl_pos(x, y, z, giro)
  local pos = game.pos.new({ o = vector3.new({ x = x, y = y, z = z or 0 }) })
  pcall(function() pos:rotZ(giro or 0) end)
  return pos
end

-- primeiro quadro com o meu agente: ponto de partida (host no ponto 0, PC2 no 32 ou 70 m a frente), virado para o
-- outro; altura do chao para conferir o terreno; primeira leva de soldados
function CO.bl_inicio()
  local D = CO.dl
  D.iniciou = true
  local A, B
  if pcall(game.entry_point_get_position, 3, 0) then
    local p = game.pos3
    A = { x = p.o.x, y = p.o.y, z = p.o.z, g = 0 }
    local okR, r = pcall(function() return p.rot:getRot() end)
    if okR and r and r.z then A.g = r.z end
  else
    A = { x = D.x or 0, y = D.y or 0, z = D.z or 0, g = D.giro or 0 }
  end
  if pcall(game.entry_point_get_position, 4, 32) then
    local q = game.pos4
    if q and q.o and (q.o.x - A.x) ^ 2 + (q.o.y - A.y) ^ 2 > 30 * 30 then B = { x = q.o.x, y = q.o.y } end
  end
  if not B then
    local th = math.rad(A.g)
    B = { x = A.x - math.sin(th) * 70, y = A.y + math.cos(th) * 70 }
  end
  A, B = CO.bl_afastar(A, B)
  -- v106: um ponto por lado (o time 0 em A, o time 1 em B; no cerco/vila, os pontos de entrada do jogo base)
  local P = CO.bl_pontos(A, B)
  D.ini = P[D.lado]
  D.iniN = P[2]
  local g = D.ini.g
  local eu, ele = D.ini, P[1 - D.lado]
  CO.bl_por_eu()
  D.porAte = getTime() + 3000                            -- v107: confere a posicao nos 3 primeiros segundos
  pcall(game.team_set_leader, 0, D.eu)
  pcall(game.agent_set_slot, D.eu, CO.SLOT_MEU, 1)       -- v106: "Nos" no painel de ordens
  local h = {}
  for i = -1, 1 do
    for j = -1, 1 do
      local z = CO.bl_chao(A.x + i * 40, A.y + j * 40, nil)
      h[#h + 1] = z and tostring(math.floor(z * 10 + 0.5)) or "x"
    end
  end
  D.terreno = table.concat(h, ",")
  local n = math.max(0, math.min((D.cota or 1) - 1, #D.reserva))
  for _ = 1, n do D.fila[#D.fila + 1] = table.remove(D.reserva, 1) end
  D.ondaT, D.cont = getTime(), 0
  CO.dl_log(string.format("batalha: comeco em (%.1f, %.1f) virado %.0f graus; o outro em (%.1f, %.1f); cota %d, " ..
    "%d entram agora, %d na reserva; chao %s", eu.x, eu.y, g, ele.x, ele.y, D.cota or 0, n, #D.reserva, D.terreno))
  if D.donoNpc and D.iniN then
    local k = math.max(0, math.min(D.cotaN or 0, #D.npcRes))
    for _ = 1, k do D.npcFila[#D.npcFila + 1] = table.remove(D.npcRes, 1) end
    D.ondaTN, D.contN = getTime(), 0
    CO.dl_log(string.format("batalha: %s (no meu PC) em (%.1f, %.1f); cota %d, %d entram agora, %d na reserva",
      D.conj.nomeN, D.iniN.x, D.iniN.y, D.cotaN or 0, k, #D.npcRes))
  end
end

-- v107: leva o meu agente (e o cavalo: montado, agent_set_position so no cavaleiro nao move) ao ponto de partida
function CO.bl_por_eu()
  local D = CO.dl
  if not (D and D.ini and D.eu and D.eu >= 0) then return end
  local pos = CO.bl_pos(D.ini.x, D.ini.y, D.ini.z, D.ini.g)
  local okH, h = pcall(game.agent_get_horse, 0, D.eu)
  h = okH and co_num(h) or -1
  if h >= 0 then pcall(game.agent_set_position, h, pos) end
  pcall(game.agent_set_position, D.eu, pos)
end

-- v107: no teste o PC2 (a cavalo) ficou no ponto do outro lado: ate D.porAte, se estiver a mais de 5 m, move de novo
function CO.bl_por_conferir(agora)
  local D = CO.dl
  if not (D and D.porAte and D.ini and D.eu and D.eu >= 0) then return end
  if agora > D.porAte then D.porAte = nil; return end
  if not pcall(game.agent_get_position, 2, D.eu) then return end
  local p = game.pos2
  if not (p and p.o) then return end
  local d2 = (p.o.x - D.ini.x) ^ 2 + (p.o.y - D.ini.y) ^ 2
  if d2 > 25 then
    if not D.porLog then
      D.porLog = true
      CO.dl_log(string.format("batalha: eu estava em (%.1f, %.1f), longe do meu ponto; movi de novo", p.o.x, p.o.y))
    end
    CO.bl_por_eu()
  end
end

-- v135: tarefa em dupla: quem ja lutava continua onde estava; quem veio ajudar entra ao lado dele (um lado com o chao na
-- mesma altura: nao cai de uma ponte ou de um barranco). Os inimigos nascem onde estavam (CO.bl_nascer)
function CO.tarefa_pontos(Cj)
  local p = Cj.pos
  local th = math.rad(p.g)
  local ax, ay = -math.sin(th), math.cos(th)              -- para a frente
  local base, lugar = CO.bl_chao(p.x, p.y, p.z) or p.z, nil
  for _, d in ipairs({ { ay, -ax }, { -ay, ax }, { -ax, -ay }, { ax, ay } }) do
    local x, y = p.x + d[1] * 1.2, p.y + d[2] * 1.2
    local z = CO.bl_chao(x, y, nil)
    if z and math.abs(z - base) < 0.5 then lugar = { x = x, y = y, z = p.z + (z - base), g = p.g }; break end
  end
  lugar = lugar or { x = p.x, y = p.y, z = p.z, g = p.g }
  return { [Cj.ini] = { x = p.x, y = p.y, z = p.z, g = p.g }, [1 - Cj.ini] = lugar,
           [2] = { x = p.x + ax * 15, y = p.y + ay * 15, z = p.z, g = p.g + 180 } }
end

-- v135: onde nasce este inimigo: onde estava na missao de antes, ou num ponto de entrada longe de mim (os que chegam depois)
function CO.tarefa_ponto_npc(tr)
  local Cj, D = CO.dl.conj, CO.dl
  local L = Cj.npos and Cj.npos[tr]
  if L and #L > 0 then return table.remove(L) end
  local pontos, P = {}, PVP.PONTOS[Cj.modo]
  for _, e in ipairs(P and P.def or {}) do
    if pcall(game.entry_point_get_position, 4, e) and game.pos4 and game.pos4.o then
      local q = game.pos4.o
      if not (q.x == 0 and q.y == 0) and (q.x - D.ini.x) ^ 2 + (q.y - D.ini.y) ^ 2 > 12 * 12 then
        pontos[#pontos + 1] = { x = q.x, y = q.y, z = q.z, g = 0 }
      end
    end
  end
  return pontos[1] and pontos[math.random(1, #pontos)] or nil
end

-- v106: ponto de partida de cada lado. Campo: time 0 em A, time 1 em B (dois lados no mesmo time: lado a lado, 40 m).
-- Cerco/vila (PVP.PONTOS): quem comecou a batalha nos pontos de ataque, o outro time nos de defesa (altura do ponto:
-- muralhas ficam em cima, nao no chao)
function CO.bl_pontos(A, B)
  local D = CO.dl
  local Cj = D.conj
  if Cj and Cj.pos and CO.TAREFA[Cj.modo] then return CO.tarefa_pontos(Cj) end     -- v135
  local function time(l) return Cj and Cj.time[l] or l end
  local lados = Cj and { Cj.ini, 1 - Cj.ini, 2 } or { 0, 1 }
  local L = Cj and PVP.PONTOS[Cj.modo] or nil
  local base = {}
  if L then
    local tIni = time(Cj.ini)
    if Cj.def then tIni = 1 - tIni end               -- v129: quem comecou defende: quem ataca e o outro time
    for t = 0, 1 do
      base[t] = {}
      for _, e in ipairs((t == tIni) and L.atk or L.def) do
        if pcall(game.entry_point_get_position, 4, e) and game.pos4 and game.pos4.o then
          local q = game.pos4.o
          if not (q.x == 0 and q.y == 0) then base[t][#base[t] + 1] = { x = q.x, y = q.y, z = q.z } end
        end
      end
    end
    if #base[0] == 0 or #base[1] == 0 then L = nil end
  end
  if not L then base = { [0] = { { x = A.x, y = A.y, z = A.z } }, [1] = { { x = B.x, y = B.y, z = A.z } } } end
  local P, usados = {}, { [0] = 0, [1] = 0 }
  for _, l in ipairs(lados) do
    local t = time(l)
    local k = usados[t]
    usados[t] = k + 1
    local b = base[t][(k % #base[t]) + 1]
    local alvo = base[1 - t][1]
    local g = math.deg(math.atan2(-(alvo.x - b.x), alvo.y - b.y))
    local th = math.rad(g)
    local lado = 0
    if not L and k > 0 then lado = (k == 1) and 40 or -40
    elseif L and k >= #base[t] then lado = (k - #base[t] + 1) * 3 end
    local x, y = b.x + math.cos(th) * lado, b.y + math.sin(th) * lado
    local z = L and b.z or CO.bl_chao(x, y, b.z)
    P[l] = { x = x, y = y, z = z, g = g }
  end
  return P
end

-- v106: time do lado l NESTE jogo: 0 = o meu, 1 = inimigos
-- v115b: 2 = aliado (o outro jogador ou o NPC do meu lado), como os lordes aliados do jogo base
-- (script_agent_reassign_team). No time 0 o jogo tratava os soldados dele como meus: marcador sobre a cabeca,
-- cores das mensagens de morte e ate as minhas ordens valiam para eles
function CO.bl_time_local(l)
  local D = CO.dl
  local Cj = D and D.conj
  local t = Cj and Cj.time[l] or l
  if t ~= ((D and D.meuTime) or 0) then return 1 end
  if Cj and l ~= D.lado then return 2 end
  return 0
end

-- v106: afasta os dois pontos de partida (pelo menos CO.BL_DIST m), sem sair do mapa (margem de 25 m)
function CO.bl_afastar(A, B)
  local dx, dy = B.x - A.x, B.y - A.y
  local d = math.sqrt(dx * dx + dy * dy)
  if d < 1 then return A, B end
  local ux, uy = dx / d, dy / d
  local mx, my = (A.x + B.x) / 2, (A.y + B.y) / 2
  local meio = math.max(d, CO.BL_DIST) / 2
  local x0, y0, x1, y1
  if pcall(game.get_scene_boundaries, 2, 3) and game.pos2 and game.pos3 then
    x0, y0 = math.min(game.pos2.o.x, game.pos3.o.x) + 25, math.min(game.pos2.o.y, game.pos3.o.y) + 25
    x1, y1 = math.max(game.pos2.o.x, game.pos3.o.x) - 25, math.max(game.pos2.o.y, game.pos3.o.y) - 25
  end
  local function dentro(m)
    if not x0 then return true end
    for _, s in ipairs({ -1, 1 }) do
      local x, y = mx + s * ux * m, my + s * uy * m
      if x < x0 or x > x1 or y < y0 or y > y1 then return false end
    end
    return true
  end
  while meio > d / 2 and not dentro(meio) do meio = math.max(d / 2, meio - 5) end
  if meio <= d / 2 then return A, B end
  local A2 = { x = mx - ux * meio, y = my - uy * meio, z = A.z, g = A.g }
  local B2 = { x = mx + ux * meio, y = my + uy * meio }
  return A2, B2
end

-- um soldado meu atras do meu ponto de partida (filas de 15, como no servidor). v106: sempre a partir do ponto
-- de partida (antes usava a posicao do jogador na hora; no 1o quadro ela ainda era a antiga e os soldados do PC2
-- nasciam no meio do exercito do host)
-- v106: npc = soldado do grupo NPC (so no PC do dono): nasce no ponto do NPC, no time local dele
function CO.bl_nascer(tr, npc)
  local D = CO.dl
  local ali = not npc and tr >= CO.ALIADO            -- v129: soldado aliado (guarnicao, lorde): time 2
  if ali then tr = tr - CO.ALIADO end
  local B = npc and D.iniN or D.ini
  local bx, by, g = B.x, B.y, B.g
  local i
  if npc then i = D.contN or 0; D.contN = i + 1 else i = D.cont or 0; D.cont = i + 1 end
  local th = math.rad(g)
  local tras, lado, z
  if D.conj and PVP.PONTOS[D.conj.modo] then
    -- cerco/vila: bem juntos no ponto de entrada (como o jogo base; nas muralhas, espalhar derruba gente)
    local fila, col = math.floor(i / 5) % 6, i % 5
    tras, lado = -(0.5 + fila * 0.8), (col - 2) * 0.8
  else
    local fila, col = math.floor(i / 15), i % 15
    tras, lado = -(4 + fila * 1.8), (col - 7) * 1.6
  end
  local x = bx - math.sin(th) * tras + math.cos(th) * lado
  local y = by + math.cos(th) * tras + math.sin(th) * lado
  if D.conj and PVP.PONTOS[D.conj.modo] then z = B.z + 0.2 else z = CO.bl_chao(x, y, B.z) end
  local lp = npc and D.conj and CO.TAREFA[D.conj.modo] and CO.tarefa_ponto_npc(tr)          -- v135
  if lp then x, y, z, g = lp.x, lp.y, lp.z + 0.1, lp.g end
  pcall(game.set_spawn_position, CO.bl_pos(x, y, z, g))
  game.reg0 = -1
  CO.dlTimeNovo = npc and CO.bl_time_local(2) or (ali and 2 or 0)     -- v115: a bandeira ja nasce com o time certo
  pcall(game.spawn_agent, tr)
  CO.dlTimeNovo = nil
  local a = co_num(game.reg0) or -1
  if a < 0 then
    D.nFalhou = (D.nFalhou or 0) + 1
    if D.nFalhou == 1 then CO.dl_log("batalha: um soldado (tropa " .. tr .. ") nao nasceu") end
    return
  end
  if D.conj and PVP.CERCO[D.conj.modo] then          -- v106: cerco a pe
    local okH, h = pcall(game.agent_get_horse, 0, a)
    h = okH and co_num(h) or -1
    if h >= 0 then
      pcall(game.agent_set_horse, a, -1)                 -- v107: desmonta na hora (como no cerco do servidor)
      if not pcall(game.remove_agent, h) then pcall(game.agent_fade_out, h) end
    end
  end
  pcall(game.agent_set_is_alarmed, a, 1)               -- v119d: em alerta (calmo, seguia o jogador)
  if npc then
    pcall(game.agent_set_team, a, CO.bl_time_local(2))
    D.npcMeus[a] = tr
  elseif ali then
    pcall(game.agent_set_team, a, 2)
    D.meus[a], D.aliA[a] = tr, true
  else
    pcall(game.agent_set_team, a, 0)
    pcall(game.agent_set_slot, a, CO.SLOT_MEU, 1)
    D.meus[a] = tr
  end
end

-- v119d (relato do teste de 15/12): na batalha conjunta (mais na vila) e entre jogadores, 2 soldados MEUS ficavam
-- grudados no jogador a batalha inteira, com a IA de companheiro de cidade. O spawn_agent faz o agente nascer CALMO
-- (sem aif_start_alarmed, como os moradores e companheiros que andam atras do jogador na cidade); os que viam o
-- inimigo logo acordavam, os outros seguiam o jogador. Agora todo soldado de batalha nasce em alerta (CO.bl_nascer)
-- e, a cada 1 s, quem ainda estiver calmo e posto em alerta. (Na emboscada da cidade nada muda: e outra missao.)
function CO.bl_alarmar()
  local D = CO.dl
  for _, lista in ipairs({ D.meus or {}, D.npcMeus or {} }) do
    for a in pairs(lista) do
      local okV, vivo = pcall(game.agent_is_alive, a)
      if okV and vivo == true then
        local okA, alerta = pcall(game.agent_is_alarmed, a)
        if not (okA and alerta == true) then
          pcall(game.agent_set_is_alarmed, a, 1)
          if not D.alarmeLog then
            D.alarmeLog = true
            CO.dl_log("batalha: soldado " .. a .. " estava calmo (seguia o jogador); posto em alerta")
          end
        end
      end
    end
  end
end

function CO.bl_contar()
  local D = CO.dl
  local n = 0
  for a in pairs(D.meus) do
    local ok, vivo = pcall(game.agent_is_alive, a)
    if ok and vivo == true then n = n + 1 end
  end
  D.nVivos = n
  return n
end

-- v106: soldados vivos do NPC (no PC do dono)
function CO.bl_contar_npc()
  local D = CO.dl
  local n = 0
  for a in pairs(D.npcMeus or {}) do
    local ok, vivo = pcall(game.agent_is_alive, a)
    if ok and vivo == true then n = n + 1 end
  end
  D.nVivosN = n
  return n
end

-- v106: NPC sem ninguem vivo, na fila ou na reserva (dono: contado aqui; o outro PC: pela mensagem)
function CO.bl_npc_acabou()
  local D = CO.dl
  if not D.conj then return false end
  if D.donoNpc then
    return D.iniciou and #D.npcFila == 0 and #D.npcRes == 0 and CO.bl_contar_npc() == 0 or false
  end
  return (D.O and D.O.npcAcabou) == true
end

-- cria ate 2 soldados da fila por quadro; a cada 1 s confere o reforco (abaixo de 60% da cota, 10 s entre ondas)
function CO.bl_tropas(agora)
  local D = CO.dl
  if D.sairT then return end
  for _ = 1, 2 do
    local tr = table.remove(D.fila, 1)
    if not tr then break end
    CO.bl_nascer(tr)
  end
  if D.donoNpc then                                  -- v106: os do NPC tambem (2 por quadro)
    for _ = 1, 2 do
      local tr = table.remove(D.npcFila, 1)
      if not tr then break end
      CO.bl_nascer(tr, true)
    end
  end
  if agora - (D.ondaChkT or 0) < 1000 then return end
  D.ondaChkT = agora
  if D.conj and D.conj.def then pcall(CO.bl_ordens_cerco, agora) end                 -- v129
  pcall(CO.bl_alarmar)                               -- v119d: soldado "calmo" segue o jogador como companheiro
  local cota = D.cota or 1
  local emCampo = CO.bl_contar() + (D.ko and 0 or 1) + #D.fila
  local npcCampo = D.donoNpc and (CO.bl_contar_npc() + #D.npcFila) or ((D.O and D.O.npcVivos) or 0)
  local ocupado = emCampo + ((D.O and D.O.vivos) or 0) + (D.conj and npcCampo or 0)
  local n = CO.bl_reforcar(agora, D.lado, D.reserva, D.fila, cota, emCampo, (D.tam or 150) - ocupado, "")
  if n > 0 then D.cont = 0 end
  ocupado = ocupado + n
  if D.donoNpc then
    local k = CO.bl_reforcar(agora, 2, D.npcRes, D.npcFila, D.cotaN or 0, npcCampo, (D.tam or 150) - ocupado,
                             " de " .. tostring(D.conj.nomeN))
    if k > 0 then D.contN = 0 end
  end
end

-- v129: defesa das muralhas (no PC de quem defende, que roda a guarnicao e os sitiantes): as ordens do jogo base
-- (common_siege_ai_trigger_init_2): a guarnicao segura as muralhas em volta do ponto 10, os arqueiros ficam onde estao;
-- os sitiantes atacam. Depois de 5 min os aliados tambem avancam (a luta nao fica parada)
function CO.bl_ordens_cerco(agora)
  local D = CO.dl
  if not D.donoNpc then return end
  local fase = (agora - (D.ondaT or agora) > 300000) and 2 or 1
  if D.ordAli == fase or #D.npcFila > 0 or #D.fila > 0 then return end
  D.ordAli = fase
  pcall(game.set_show_messages, 0)
  pcall(game.team_give_order, 1, 9, 2)                         -- grc_everyone, mordr_charge
  if fase == 2 then
    pcall(game.team_give_order, 2, 9, 2)
  elseif pcall(game.entry_point_get_position, 10, 10) then
    for g = 0, 8 do
      if g ~= 1 then                                           -- 1 = grc_archers
        pcall(game.team_give_order, 2, g, 0)                   -- mordr_hold
        pcall(game.team_give_order, 2, g, 7)                   -- mordr_stand_closer
        pcall(game.team_give_order, 2, g, 7)
      end
    end
    pcall(game.team_give_order, 2, 1, 11)                      -- mordr_stand_ground
    pcall(game.team_set_order_position, 2, 9, 10)
  end
  pcall(game.set_show_messages, 1)
  CO.dl_log("batalha: ordens da defesa das muralhas (fase " .. fase .. ")")
end

-- v108: uma onda de reforco de um lado (o meu ou o NPC no PC do dono), as mesmas regras do servidor:
-- campo/vila: abaixo de 60% da cota, 10 s entre ondas, sem limite (nunca passa do tamanho da batalha);
-- cerco (muralhas): as ondas do jogo base (PVP.ONDAS: atacante ate 5, defensor ate 7; a primeira depois de 10 s, 5 s
-- entre elas); saida, sala do lorde e praca: sem reforco. Acabadas as ondas, a reserva sai (nao entra mais; nao sao
-- baixas) e o fim da batalha passa a contar so quem esta em campo.
function CO.bl_reforcar(agora, lado, res, fila, cota, campo, livre, nome)
  local D = CO.dl
  if #res == 0 or cota <= 0 then return 0 end
  D.ondas = D.ondas or {}
  local W = D.ondas[lado]
  if not W then
    W = { n = 0, chk = 0, t = ((lado == 2) and D.ondaTN or D.ondaT) or agora }
    D.ondas[lado] = W
  end
  local Cj = D.conj
  local n
  if Cj and PVP.CERCO[Cj.modo] then
    local O = PVP.ONDAS[Cj.modo]
    local doIni = Cj.time[lado] == Cj.time[Cj.ini]
    local R = O and ((doIni ~= (Cj.def == true)) and O.atk or O.def)        -- v129: def = quem comecou defende
    if not R or W.n >= R.max then
      local k = #res
      for i = k, 1, -1 do res[i] = nil end
      CO.dl_log("batalha: cerco: " .. k .. " soldado(s)" .. nome .. " ficam de fora (sem mais reforcos nesta etapa)")
      return 0
    end
    W.chk = W.chk + 1
    if W.chk < R.cada then return 0 end
    W.chk = 0
    if agora - W.t < ((W.n == 0) and 10000 or 5000) or campo * 30 >= R.lim * cota then return 0 end
    W.t, W.n = agora, W.n + 1
    n = math.max(0, math.min(math.max(1, math.ceil(R.tam * cota / 30)), livre, #res))
    for _ = 1, n do fila[#fila + 1] = table.remove(res, 1) end
    CO.dl_log("batalha: cerco: onda " .. W.n .. "/" .. R.max .. nome .. ": " .. n .. " soldado(s); restam " .. #res)
    return n
  end
  if campo >= cota * 0.6 or agora - W.t < 10000 then return 0 end
  W.t = agora
  n = math.max(0, math.min(cota - campo, livre, #res))
  for _ = 1, n do fila[#fila + 1] = table.remove(res, 1) end
  if n > 0 then CO.dl_log("batalha: reforco" .. nome .. ": " .. n .. " soldado(s); restam " .. #res .. " na reserva") end
  return n
end

-- meus soldados vivos -> D.trTxt (vai na mensagem)
function CO.bl_ler_tropas()
  local D = CO.dl
  local T = {}
  local function v(f, ...)
    local ok, x = pcall(f, 0, ...)
    return ok and co_num(x) or nil
  end
  -- v106: os do NPC (so no PC do dono) vao junto, com ":2" no fim (lado 2)
  local nMeus = 0
  for _, lista in ipairs({ { D.meus, "" }, { D.npcMeus or {}, ":2" } }) do
    for a, tr in pairs(lista[1]) do
      local okV, vivo = pcall(game.agent_is_alive, a)
      if okV and vivo == true and pcall(game.agent_get_position, 1, a) then
        local p = game.pos1
        local okR, r = pcall(function() return p.rot:getRot() end)
        local cav = v(game.agent_get_horse, a)
        T[#T + 1] = string.format("%d:%d:%d:%d:%d:%d:%d:%d:%d:%d:%d:%d", a, tr, math.floor(p.o.x * 10 + 0.5),
          math.floor(p.o.y * 10 + 0.5), math.floor(p.o.z * 10 + 0.5), math.floor(((okR and r and r.z) or 0) + 0.5),
          v(game.store_agent_hit_points, a, 0) or 100, v(game.agent_get_attack_action, a) or 0,
          v(game.agent_get_action_dir, a) or 0, v(game.agent_get_defend_action, a) or 0,
          v(game.agent_get_wielded_item, a, 0) or -1, (cav and cav >= 0) and 1 or 0) .. lista[2] ..
          ((lista[2] ~= "" and D.tnEntA and D.tnEntA[a]) and (":" .. D.tnEntA[a]) or "")   -- v120: torneio
        if lista[2] == "" then nMeus = nMeus + 1 end
      end
    end
  end
  D.trTxt = table.concat(T, "/")
  D.nVivos = nMeus
end

-- boneco que o outro PC disse que caiu: morre aqui (o filtro de golpe deixa passar)
-- v107: o golpe vem de quem matou de verdade (cod de CO.bl_cod_matador, do PC dele). Antes era sempre o meu jogador:
-- toda morte dos soldados do outro contava como minha e o XP todo vinha para mim. Sem matador conhecido: ele mesmo.
function CO.bl_matar(a, cod)
  local D = CO.dl
  if not a or a < 0 then return end
  D.matar[a] = true
  cod = tostring(cod or "")
  local quem
  if cod == "e" then quem = D.eu                                   -- fui eu
  elseif cod == "j" then quem = D.bon                              -- o outro jogador
  else
    local t, id = cod:match("^([mo])(%d+)$")
    id = tonumber(id or "")
    if t == "m" and id then quem = D.bons[id] and D.bons[id].a    -- soldado dele (o boneco aqui)
    elseif t == "o" and id then quem = id end                      -- soldado meu
  end
  if quem and quem >= 0 then
    local okV, vivo = pcall(game.agent_is_alive, quem)
    if not (okV and vivo == true) then quem = nil end
  end
  quem = (quem and quem >= 0) and quem or a
  pcall(game.agent_deliver_damage_to_agent, quem, a, 1000)
  local okV, vivo = pcall(game.agent_is_alive, a)
  if okV and vivo == true then pcall(game.agent_fade_out, a) end
end

function CO.bl_criar_tropa(S)
  local D = CO.dl
  pcall(game.set_spawn_position, CO.bl_pos(S.x, S.y, S.z, S.giro))
  game.reg0 = -1
  CO.dlTimeNovo = CO.bl_time_local((S.lado == 2) and 2 or (1 - (D.lado or 0)))   -- v115
  pcall(game.spawn_agent, S.tr)
  CO.dlTimeNovo = nil
  local a = co_num(game.reg0) or -1
  if a < 0 then return nil end
  -- v106: soldado do outro jogador ou do NPC (lado 2): aliado aqui se o time dele e o meu
  pcall(game.agent_set_team, a, CO.bl_time_local((S.lado == 2) and 2 or (1 - (D.lado or 0))))
  pcall(game.agent_ai_set_aggressiveness, a, 0)
  local okH, h = pcall(game.agent_get_horse, 0, a)
  h = okH and co_num(h) or -1
  if h >= 0 then
    D.bonCav[h] = true
    if S.cav == 0 then CO.bl_matar(h); h = -1 end      -- o dele esta a pe (o cavalo daqui some)
  end
  return { a = a, cav = h }
end

-- bonecos dos soldados do outro: cria (ate 3 por quadro), move e mata quem sumiu da lista dele
function CO.bl_bonecos(agora)
  local D = CO.dl
  local O = D.O
  if not (O and O.tr and O.st >= 1) then return end
  local novo = (D.trT ~= O.t)
  D.trT = O.t
  if (O.ger or 0) ~= (D.gerVista or 0) then
    -- v100: a missao dele foi reaberta: os agentes dele sao outros; os bonecos velhos saem e os novos nascem
    D.gerVista = O.ger or 0
    for _, E in pairs(D.bons) do CO.bl_matar(E.a) end
    D.bons, D.mortosK = {}, {}
    CO.dl_log("batalha: a batalha do outro foi reaberta; refazendo os soldados dele")
  end
  if novo then
    for k, E in pairs(D.bons) do
      if not O.tr[k] then
        CO.bl_matar(E.a, O.mortes and O.mortes[tostring(k)])
        D.bons[k], D.mortosK[k] = nil, true
      end
    end
  end
  local criados = 0
  for k, S in pairs(O.tr) do
    local E = D.bons[k]
    if not E then
      if not D.mortosK[k] and not D.sairT and criados < 3 then
        criados = criados + 1
        -- v120: torneio: o boneco e o lutador que ja nasceu aqui no mesmo ponto de entrada (mesmas armas)
        if D.tn then E = CO.tn_adotar(S) else E = CO.bl_criar_tropa(S) end
        if E then
          E.lado = (S.lado == 2) and 2 or (1 - (D.lado or 0))     -- v132
          E.k = k                                        -- v107: o agente dele (para dizer quem matou)
          D.bons[k], D.bonDe[E.a] = E, E
        elseif not D.tn then
          D.mortosK[k] = true
        end
      end
    else
      if novo then
        CO.dl_acao(E.a, S, E)
        if S.golpe == 1 or S.golpe == 2 then E.atkT = agora end
        if S.cav == 0 and E.cav and E.cav >= 0 then CO.bl_matar(E.cav); E.cav = -1 end
      end
      -- v100: a cada quadro, enquanto vivo (o que caiu fica onde caiu)
      local okV, vivo = pcall(game.agent_is_alive, E.a)
      if okV and vivo == true then
        CO.dl_seguir(E.a, S, E, E.cav)
        CO.dl_conter(E.a, S, E)
      end
    end
  end
end

-- o chao daqui e o de la batem? (uma vez, quando chega o dele)
function CO.bl_terreno_ver()
  local D = CO.dl
  if D.terrenoVisto or not D.terreno then return end
  local O = D.O
  if not (O and O.terreno and O.terreno ~= "") then return end
  D.terrenoVisto = true
  local a, b = {}, {}
  for v in D.terreno:gmatch("[^,]+") do a[#a + 1] = tonumber(v) end
  for v in O.terreno:gmatch("[^,]+") do b[#b + 1] = tonumber(v) end
  local dif = 0
  for i = 1, math.max(#a, #b) do
    if not (a[i] and b[i]) or math.abs(a[i] - b[i]) > 10 then dif = dif + 1 end
  end
  CO.dl_log("batalha: chao aqui " .. D.terreno .. " | la " .. O.terreno .. " -> " .. dif .. " ponto(s) diferente(s)")
  if dif > 2 then
    pcall(game.display_message, TR("Aviso: o terreno saiu diferente nos dois jogos; os soldados do outro podem " ..
      "aparecer fora do lugar.", "Warning: the terrain came out different in the two games; the other player's " ..
      "soldiers may look out of place.",
      "Uyar\196\177: arazi iki oyunda farkl\196\177 olu\197\159tu; di\196\159er oyuncunun askerleri yanl\196\177\197\159 yerde g\195\182r\195\188nebilir."), 0xFF6666)
  end
end

-- fim. venc = lado vencedor (host 0, PC2 1), -1 = sem vencedor/empate, -9 = nao houve luta
function CO.dl_fim(agora, venc, motivo, fugiu, pct, moral)
  local D = CO.dl
  if D.sairT then return end
  D.sairT, D.venc = agora + CO.DL_SAIR, venc
  D.res = { venc = venc, motivo = motivo, fugiu = fugiu, pct = pct or 0, moral = moral or 0 }
  -- v106: venc/fugiu sao TIMES (na batalha entre jogadores time = lado: host 0, PC2 1)
  local meu = D.meuTime or ((D.papel == "host") and 0 or 1)
  local nomeO = (D.O and D.O.nome and D.O.nome ~= "") and D.O.nome or co_nomeJ()
  if D.conj and D.conj.time[1 - D.lado] == meu then nomeO = D.conj.nomeN end   -- aliados: o inimigo e o NPC
  local txt
  if D.batalha then
    if venc == meu then
      txt = TR("Voce venceu a batalha contra " .. nomeO .. "!", "You won the battle against " .. nomeO .. "!", nomeO .. " ile sava\197\159\196\177 kazand\196\177n\196\177z!")
    elseif venc == 1 - meu then
      txt = (fugiu == meu) and TR("Voce recuou da batalha.", "You retreated from the battle.", "Sava\197\159tan geri \195\167ekildiniz.")
            or TR("Voce perdeu a batalha contra " .. nomeO .. ".", "You lost the battle against " .. nomeO .. ".", nomeO .. " ile sava\197\159\196\177 kaybettiniz.")
    elseif venc == -1 then
      txt = (motivo == "empate") and TR("A batalha terminou empatada.", "The battle ended in a draw.", "Sava\197\159 berabere bitti.")
            or TR("A batalha acabou sem vencedor (sem resposta do outro jogador).",
                  "The battle ended without a winner (no answer from the other player).",
      "Sava\197\159 kazanans\196\177z bitti (di\196\159er oyuncudan cevap yok).")
    else
      txt = TR("A batalha nao aconteceu.", "The battle did not happen.", "Sava\197\159 ger\195\167ekle\197\159medi.")
    end
  elseif venc == meu then
    txt = TR("Voce venceu o duelo contra " .. nomeO .. "!", "You won the duel against " .. nomeO .. "!", nomeO .. " ile d\195\188elloyu kazand\196\177n\196\177z!")
  elseif venc == 1 - meu then
    txt = (fugiu == meu) and TR("Voce desistiu do duelo.", "You gave up the duel.", "D\195\188ellodan vazge\195\167tiniz.")
          or TR("Voce perdeu o duelo contra " .. nomeO .. ".", "You lost the duel against " .. nomeO .. ".", nomeO .. " ile d\195\188elloyu kaybettiniz.")
  elseif venc == -1 then
    txt = TR("O duelo acabou sem vencedor (sem resposta do outro jogador).",
             "The duel ended without a winner (no answer from the other player).",
      "D\195\188ello kazanans\196\177z bitti (di\196\159er oyuncudan cevap yok).")
  else
    txt = TR("O duelo nao aconteceu.", "The duel did not happen.", "D\195\188ello ger\195\167ekle\197\159medi.")
  end
  -- v101: como na versao do servidor: VITORIA/DERROTA em cor e volta ao mundo em 5 s (contagem na tela)
  local cor = 0xFFAA33
  if venc == meu then txt, cor = TR("VITORIA! ", "VICTORY! ", "ZAFER! ") .. txt, 0x66FF66
  elseif venc == 1 - meu then txt, cor = ((fugiu == meu) and "" or TR("DERROTA! ", "DEFEAT! ", "YEN\196\176LG\196\176! ")) .. txt, 0xFF6666 end
  pcall(game.display_message, txt .. TR(" Voltando em 5 segundos...", " Returning in 5 seconds...", " 5 saniye i\195\167inde d\195\182n\195\188l\195\188yor..."), cor)
  D.contagem = 5
  CO.dl_log("batalha: " .. (D.batalha and "batalha" or "duelo") .. ": fim (" .. tostring(motivo) .. ", vencedor " ..
            tostring(venc) .. ")")
  if D.papel == "host" and venc ~= -9 then
    -- v98: na batalha o resultado e gravado na saida (as baixas finais do PC2 ainda chegam nesses segundos)
    if D.batalha then D.resPend = true else CO.dl_resultado(venc, motivo, fugiu) end
  end
  CO.dl_enviar(true)
end

-- (host) resultado no formato do servidor: o CO.pvp_tick aplica e manda ao PC2 ao voltar ao mundo
function CO.dl_resultado(venc, motivo, fugiu, pct, moral)
  local D = CO.dl
  local O = D.O or {}
  local bat = D.batalha
  game.str_store_troop_name(5, game.const.trp_player)
  local preso = 0
  local Cj = D.conj
  if Cj and Cj.time[0] == Cj.time[1] then
    -- v106 (como no servidor): os dois juntos contra o NPC: se o NPC venceu, os dois ficam presos com ele
    if venc == Cj.time[2] and (motivo == "exercito" or motivo == "saiu") then preso = 1 end
    if Cj.modo == "covil" or Cj.modo == "emboscada" then preso = 0 end       -- v135: como no jogo base
  elseif bat and venc >= 0 and (motivo == "exercito" or motivo == "saiu") and math.random(1, 100) <= 33 then
    preso = 1
  end
  local ko0, ko1
  if bat then
    ko0, ko1 = D.ko and 1 or 0, O.ko or 0
  else
    ko0, ko1 = (venc == 1) and 1 or 0, (venc == 0) and 1 or 0
  end
  local L = {
    "id=" .. tostring(D.did) .. tostring(math.random(10, 99)),
    "mundo=" .. tostring(CO.mundo_id("host")),
    "vencedor=" .. venc, "motivo=" .. motivo, "preso=" .. preso, "duelo=" .. (bat and 0 or 1),
    "l0nome=" .. CO.dl_limpo(game.s5),
    "l0mortos=" .. (bat and CO.bl_lista_txt(D.baixas.m) or ""),
    "l0feridos=" .. (bat and CO.bl_lista_txt(D.baixas.f) or ""),
    "l0ko=" .. ko0,
    "l1nome=" .. CO.dl_limpo(O.nome or ghostNome),
    "l1mortos=" .. (bat and (O.mortos or "") or ""),
    "l1feridos=" .. (bat and (O.feridos or "") or ""),
    "l1ko=" .. ko1,
  }
  if fugiu then
    L[#L + 1] = "fugiu=" .. fugiu
    L[#L + 1] = "fuga_pct=" .. (pct or 0)
    L[#L + 1] = "fuga_moral=" .. (moral or 0)
  end
  if Cj then
    -- v106: batalha conjunta no formato do servidor (vencedor e fugiu sao TIMES; lado 2 = o grupo NPC)
    local nm, nf
    if D.donoNpc then nm, nf = CO.bl_lista_txt(D.npcBaixas.m), CO.bl_lista_txt(D.npcBaixas.f)
    else nm, nf = O.npcM or "", O.npcF or "" end
    L[#L + 1] = "conj=1"
    L[#L + 1] = "npc=" .. tostring(Cj.npc or -1)
    L[#L + 1] = "ini=" .. Cj.ini
    for l = 0, 2 do L[#L + 1] = "l" .. l .. "time=" .. Cj.time[l] end
    L[#L + 1] = "tipo=" .. tostring(Cj.tipo)
    L[#L + 1] = "modo=" .. tostring(Cj.modo)
    L[#L + 1] = "l2nome=" .. Cj.nomeN
    L[#L + 1] = "l2mortos=" .. nm
    L[#L + 1] = "l2feridos=" .. nf
    L[#L + 1] = "l2ko=0"
    -- v129: aliados de quem comecou (guarnicao, lordes) e os grupos de cada lado
    local am, af
    if D.donoNpc then am, af = CO.bl_lista_txt(D.aliBaixas.m), CO.bl_lista_txt(D.aliBaixas.f)
    else am, af = O.aliM or "", O.aliF or "" end
    L[#L + 1] = "almortos=" .. am
    L[#L + 1] = "alferidos=" .. af
    L[#L + 1] = "algr=" .. Cj.agr
    L[#L + 1] = "npcgr=" .. Cj.ngr
  end
  escrever(CO.PVP_RES, table.concat(L, "\r\n") .. "\r\n")
  log("batalha: resultado " .. (bat and "da batalha" or "do duelo") .. " gravado (vencedor " .. venc .. ", " ..
      motivo .. ", preso " .. preso .. ")")
end

-- v106: fim da conjunta. Um TIME perde quando todos os lados dele acabaram (jogador caido sem soldados nem reserva,
-- ou o NPC sem ninguem). Quem foge leva o time junto (como no servidor). O host decide; o PC2 segue o host.
-- Devolve true se a luta acabou.
function CO.bl_regras_conj(agora)
  local D = CO.dl
  local O, Cj = D.O, D.conj
  if not (O and O.t) then return false end
  local outro = 1 - D.lado
  local tO = Cj.time[outro]
  if O.st == 3 then
    local pct, moral = tostring(O.fuga or ""):match("(%d+)/(%d+)")
    CO.dl_fim(agora, 1 - tO, "fuga", tO, tonumber(pct) or 0, tonumber(moral) or 0)
    return true
  end
  if D.papel ~= "host" then
    if O.venc ~= -9 then CO.dl_fim(agora, O.venc, "host"); return true end
    return false
  end
  if not D.iniciou then return false end
  local feito = { [D.lado] = (D.st == 2), [outro] = (O.st == 2 or O.st == 4), [2] = CO.bl_npc_acabou() }
  local acabou = { [0] = true, [1] = true }
  for l = 0, 2 do if not feito[l] then acabou[Cj.time[l]] = false end end
  if acabou[0] and acabou[1] then CO.dl_fim(agora, -1, "empate"); return true end
  if acabou[0] then CO.dl_fim(agora, 1, "exercito"); return true end
  if acabou[1] then CO.dl_fim(agora, 0, "exercito"); return true end
  return false
end

function CO.dl_regras(agora)
  local D = CO.dl
  if D.sairT then return end
  if D.tn then return CO.tn_regras(agora) end         -- v120: torneio (o dono decide o fim)
  local O = D.O
  local meu = (D.papel == "host") and 0 or 1
  if D.batalha then
    -- v98: meu lado acabou: eu caido, nenhum soldado vivo, ninguem na fila nem na reserva
    if D.st == 1 and D.iniciou then
      if not D.ko and D.eu and D.eu >= 0 then
        local ok, vivo = pcall(game.agent_is_alive, D.eu)
        if ok and vivo == false then D.ko = true end
      end
      if D.ko and #D.fila == 0 and #D.reserva == 0 and CO.bl_contar() == 0 then
        D.st = 2
        if not D.conj then                           -- v106: na conjunta quem decide e o time inteiro (abaixo)
          if O and O.st == 2 then return CO.dl_fim(agora, -1, "empate") end
          return CO.dl_fim(agora, 1 - meu, "exercito")
        end
      end
    end
  elseif D.st == 1 and D.eu and D.eu >= 0 then
    -- eu cai
    local ok, vivo = pcall(game.agent_is_alive, D.eu)
    if D.caiu or (ok and vivo == false) then
      D.st = 2
      return CO.dl_fim(agora, 1 - meu, "exercito")
    end
  end
  if D.conj then
    if CO.bl_regras_conj(agora) then return end
  elseif O and O.t then
    if O.st == 2 then return CO.dl_fim(agora, meu, "exercito") end
    if O.st == 3 then
      local pct, moral = tostring(O.fuga or ""):match("(%d+)/(%d+)")
      return CO.dl_fim(agora, meu, "fuga", 1 - meu, tonumber(pct) or 0, tonumber(moral) or 0)
    end
    if D.papel ~= "host" and O.venc ~= -9 then return CO.dl_fim(agora, O.venc, "host") end
    if O.st == 4 then return CO.dl_fim(agora, (D.bon and -1) or -9, "saiu") end
  end
  if not (O and O.st >= 1) then
    if agora - (D.entrouT or agora) > CO.DL_SEM_OUTRO then return CO.dl_fim(agora, -9, "sem_outro") end
  else
    -- v105: silencio so encerra a luta se a CONEXAO caiu (o auxiliar diz). Jogo do outro pausado/minimizado (sem
    -- mensagens, mas conectado): a luta espera; ele pode voltar, fugir ou perder
    local sil = agora - (D.ultT or agora)
    if sil > 5000 then
      if agora - (D.connT or -1e9) >= 1000 then
        D.connT = agora
        local okC, c = pcall(CO.conexao_ok)
        if okC and c ~= nil then D.connOk = c end
      end
      if D.connOk == false then
        CO.dl_log("batalha: a conexao com o outro jogador caiu (" .. math.floor(sil / 1000) .. " s sem mensagens)")
        return CO.dl_fim(agora, -1, "tempo")
      end
      if sil > CO.DL_SILENCIO and agora - (D.silAvisoT or -1e9) > 10000 then
        D.silAvisoT = agora
        pcall(game.display_message, TR(co_nomeJ() .. " nao responde (jogo pausado ou minimizado?). A luta continua quando voltar.",
          co_nomeJ() .. " is not responding (game paused or minimized?). The fight goes on when they come back.",
      co_nomeJ() .. " cevap vermiyor (oyun duraklat\196\177ld\196\177 veya simge durumunda m\196\177?). Geri d\195\182nd\195\188\196\159\195\188nde sava\197\159 devam eder."), 0xFFAA33)
      end
    else
      D.connOk = nil
    end
  end
end

-- a cada quadro na arena. reg0 = 1: sair da missao (volta ao menu "Carregando batalha..." -> mapa)
function coop_dl_tick()
  game.reg0 = 0
  local D, b = CO.dl, CO.batalha
  if not D then game.reg0 = 1; return end
  local agora = getTime()
  -- v99: no teste o jogo do PC1 ficou ~25 s quase parado (janela sendo arrastada/redimensionada): fica no log
  if D.ultTick and agora - D.ultTick > 400 then D.voltouT = agora end   -- v105: jogo voltou de pausa/sem foco
  if D.ultTick and agora - D.ultTick > 1000 then
    CO.dl_log(string.format("batalha: o meu jogo ficou parado %.1f s (janela arrastada, minimizada ou sem foco?)",
      (agora - D.ultTick) / 1000))
  end
  D.ultTick = agora
  local ok, err = pcall(function()
    CO.dl_eu_ler()
    if D.batalha and not D.iniciou and D.eu and D.eu >= 0 then
      if D.tn then CO.tn_inicio() else CO.bl_inicio() end     -- v120: torneio: todos ja nasceram nos pontos
    end
    CO.dl_receber(agora)
    if D.tn then CO.tn_tick(agora) end
    CO.dl_boneco()
    if D.batalha and D.iniciou then
      CO.bl_por_conferir(agora)
      CO.bl_tropas(agora)
      CO.bl_bonecos(agora)
      CO.bl_terreno_ver()
    end
    CO.dl_tiros_medir(agora)
    CO.dl_disparar(agora)
    CO.dl_regras(agora)
  end)
  if not ok and not D.erroVisto then D.erroVisto = true; CO.dl_log("batalha: erro no duelo: " .. tostring(err)) end
  -- v97: para o log: quem esta na arena (3 s depois do boneco) e as mensagens a cada 5 s
  if D.listarT and agora >= D.listarT then D.listarT = nil; CO.dl_agentes(nil, true) end
  if agora - (D.estatT or 0) >= 5000 then
    if D.estatT then
      -- v100: erro = quanto a IA do boneco se afastou entre dois quadros (corrigido no quadro); atraso da interpolacao
      local dist = (D.errN and D.errN > 0) and string.format("%.2f", D.errSoma / D.errN) or "?"
      dist = dist .. " m (atraso " .. math.floor(CO.dl_atraso()) .. " ms)"
      local extra = ""
      if D.batalha then
        local nb = 0
        for _ in pairs(D.bons or {}) do nb = nb + 1 end
        extra = string.format("; meus %d vivos, %d na fila, %d na reserva; %d bonecos de soldados dele",
          D.nVivos or 0, #(D.fila or {}), #(D.reserva or {}), nb)
      end
      if (D.nCavTele or 0) > 0 then                                   -- v120k
        extra = extra .. string.format("; %d cavalo(s) de boneco postos no lugar", D.nCavTele)
        D.nCavTele = 0
      end
      if (D.nTiros or 0) + (D.nDisp or 0) > 0 then
        extra = extra .. string.format("; tiros: %d meus enviados, %d dele disparados", D.nTiros or 0, D.nDisp or 0)
        D.nTiros, D.nDisp = 0, 0
      end
      if (D.nGolpesEnv or 0) + (D.nGolpesRec or 0) > 0 then          -- v115b
        extra = extra .. string.format("; golpes: %d meus enviados, %d dele aplicados", D.nGolpesEnv or 0, D.nGolpesRec or 0)
        D.nGolpesEnv, D.nGolpesRec = 0, 0
      end
      CO.dl_log(string.format("batalha: %d enviadas, %d recebidas em %.1f s; maior intervalo %d ms; " ..
        "erro medio dos bonecos %s; %d correcoes > 1,5 m", D.nEnv or 0, D.nRec or 0, (agora - D.estatT) / 1000,
        D.gapMax or 0, dist, D.nTele or 0) .. extra)
    end
    D.estatT, D.nEnv, D.nRec, D.gapMax, D.nTele, D.errSoma, D.errN = agora, 0, 0, 0, 0, 0, 0
  end
  if not D.bon and not D.sairT and not D.tn and agora - (D.avisoT or 0) > 6000 then
    D.avisoT = agora
    pcall(game.display_message, D.batalha
      and TR("Esperando " .. co_nomeJ() .. " entrar na batalha...", "Waiting for " .. co_nomeJ() .. " to join the battle...",
      co_nomeJ() .. " oyuncusunun sava\197\159a girmesi bekleniyor...")
      or TR("Esperando " .. co_nomeJ() .. " entrar na arena...", "Waiting for " .. co_nomeJ() .. " to enter the arena...",
      co_nomeJ() .. " oyuncusunun arenaya girmesi bekleniyor..."),
      0xFFAA33)
  end
  if D.sairT and D.contagem and agora < D.sairT then
    local falta = math.ceil((D.sairT - agora) / 1000)
    if falta < D.contagem and falta >= 1 then        -- v101: 4, 3, 2, 1
      D.contagem = falta
      pcall(game.display_message, TR("Voltando em " .. falta .. "...", "Returning in " .. falta .. "...", "D\195\182n\195\188l\195\188yor: " .. falta .. "..."), 0xFFAA33)
    end
  end
  if D.sairT and agora >= D.sairT then
    if D.st < 2 then D.st = 4 end
    if D.resPend then
      D.resPend = nil
      local R = D.res
      local okR, errR = pcall(CO.dl_resultado, R.venc, R.motivo, R.fugiu, R.pct, R.moral)
      if not okR then CO.dl_log("batalha: erro ao gravar o resultado: " .. tostring(errR)) end
    end
    CO.dl_enviar(true)
    if b then b.fase = "fim" end
    game.reg0 = 1
    return
  end
  CO.dl_enviar(false)
  -- v107: spawn_agent deixa o numero do agente novo em reg0; o agente 1 fechava a missao (cerco a pe: abria e
  -- voltava ao mapa em menos de 1 s). Aqui reg0 = 1 so no caminho de saida acima
  game.reg0 = 0
end

-- v132: FOGO AMIGO. De que lado (0, 1 jogadores; 2 = NPC) e o agente (cavalo = quem o monta); nil = nao sei
function CO.dl_lado(a)
  local D = CO.dl
  if not (D and a and a >= 0) then return nil end
  local function de(x)
    if x == D.eu or (D.meus and D.meus[x]) then return D.lado end
    if D.npcMeus and D.npcMeus[x] then return 2 end
    if D.bon and x == D.bon then return 1 - (D.lado or 0) end
    local E = D.bonDe and D.bonDe[x]
    return E and E.lado or nil
  end
  local l = de(a)
  if l then return l end
  local okH, h = pcall(game.agent_is_human, a)
  if okH and h == true then return nil end
  local okR, r = pcall(game.agent_get_rider, 0, a)
  r = okR and co_num(r) or -1
  return r >= 0 and de(r) or nil
end

-- v132 (relato: "os meus soldados batem no meu amigo quando ele vem ajudar"): dois do MESMO time so se machucam com arma
-- de longo alcance (arco, besta, arremesso, armas de fogo); espada, lanca, chute e atropelo entre aliados nao valem
function CO.dl_fogo_amigo(vitima, atacante, arma)
  local D = CO.dl
  if not (D and D.batalha) or D.tn or not atacante or atacante < 0 or atacante == vitima then return false end
  local v, a = CO.dl_lado(vitima), CO.dl_lado(atacante)
  if not (v and a) then return false end
  local T = D.conj and D.conj.time or { [0] = 0, [1] = 1 }
  if T[v] ~= T[a] then return false end
  return not CO.dl_distancia(arma)
end

-- v132: dano do MEU golpe num boneco, mostrado aqui na hora. A vida daqui e so a copia: se ela ja estava quase no fim (a
-- mensagem do dono atrasa), o golpe virava 0 ou 1 e o jogo nao fazia a reacao (o motor so interrompe com dano de 3 ou
-- mais). A copia ganha a vida que falta antes do golpe; a queda continua vindo do dono e a proxima mensagem acerta a vida
function CO.golpe_local(vitima, d)
  d = math.floor(d + 0.5)
  local function vida()
    local ok, hp = pcall(game.store_agent_hit_points, 0, vitima, 1)
    return ok and co_num(hp) or 1
  end
  local hp = vida()
  if hp - d < 1 then
    pcall(game.agent_set_hit_points, vitima, d + 1, 1)       -- (o motor limita na vida maxima)
    hp = vida()
  end
  return math.max(0, math.min(d, hp - 1))
end

-- golpe em alguem. reg0 = novo dano (-1 = nao mexe). O boneco nao perde vida (o PC dele decide).
function coop_dl_golpe(vitima, atacante, dano, arma)
  game.reg0 = -1
  local D = CO.dl
  if not D then return end
  vitima, atacante = co_num(vitima), co_num(atacante)
  if D.matar and D.matar[vitima] then return end     -- v98: o outro PC disse que esse caiu
  if D.sairT then game.reg0 = 0; return end          -- depois do fim ninguem apanha
  if D.golpeAceito and D.golpeAceito[vitima] then return end   -- v115b: golpe que o outro PC mandou (abaixo)
  if CO.dl_fogo_amigo(vitima, atacante, co_num(arma)) then       -- v132
    D.nFogoAmigo = (D.nFogoAmigo or 0) + 1
    game.reg0 = 0
    return
  end
  -- v120: torneio, no PC de quem entrou (todos os lutadores aqui sao bonecos dos NPC do dono, mesmo os que ainda nao
  -- foram ligados a um lutador de la): so o MEU golpe vale na hora (e vai na mensagem); o resto vem do PC do dono
  if D.tn and not D.tn.dono and not (D.bon and vitima == D.bon) then
    local Ev = D.bonDe and D.bonDe[vitima]
    local d = co_num(dano) or 0
    if vitima ~= D.eu and D.eu and atacante == D.eu and Ev and Ev.k and d > 0 then
      CO.bl_golpe_enviar(Ev.k, d, "j")
      game.reg0 = CO.golpe_local(vitima, d)                -- v132
      Ev.bVida = nil
    else
      game.reg0 = 0
    end
    return
  end
  -- v116: o OUTRO JOGADOR tambem: quem BATE decide (duelo e batalha). No teste quem batia no boneco via "0 pontos de
  -- dano" e nenhum stagger (so o PC dele decidia, ~200 ms depois). Agora o golpe meu (ou de um soldado meu) no boneco
  -- dele vale aqui na hora (sem matar: a queda vem do PC dele) e vai na mensagem; o PC dele aplica o mesmo golpe,
  -- a nao ser que ele estivesse defendendo naquele instante (CO.bl_golpes_aplicar)
  if D.bon and vitima == D.bon then
    local meu = (D.eu and atacante == D.eu) or (D.meus and D.meus[atacante]) or (D.npcMeus and D.npcMeus[atacante])
    local d = co_num(dano) or 0
    if not meu or d <= 0 or D.bonKo then game.reg0 = 0; return end
    if D.tn and not (D.O and (D.O.st or 0) >= 1) then game.reg0 = 0; return end   -- v120: ele ainda nao entrou
    -- "J" = o boneco aqui JA defendia e o golpe passou (lado errado/costas): vale la mesmo que ele defenda
    local okDf, df = pcall(game.agent_get_defend_action, 0, vitima)
    CO.bl_golpe_enviar((okDf and (co_num(df) or 0) > 0) and "J" or "j", d, CO.bl_cod_matador(atacante))
    game.reg0 = CO.golpe_local(vitima, d)                -- v132
    D.bVida = nil                                     -- a vida volta a ser a dele na proxima mensagem
    return
  end
  -- v116: o boneco dele (ou um soldado-boneco) acertando a MIM: aqui nao vale; o PC dele decide e manda
  if D.eu and vitima == D.eu and ((D.bon and atacante == D.bon) or (D.bonDe and D.bonDe[atacante]) or
     (D.bonCav and D.bonCav[atacante])) then
    game.reg0 = 0
    return
  end
  if D.batalha then
    -- v115b: SOLDADOS: quem BATE decide. No teste o PC que entrou depois batia num boneco, o dano era 0 aqui e so
    -- valia quando o boneco dele acertava la (~200 ms depois, as vezes nunca): stagger atrasado e "0 pontos de dano".
    -- Agora o golpe de um agente MEU num boneco de soldado vale aqui (sem matar: a morte vem do dono) e vai na
    -- mensagem; o dono aplica. Jogador (o boneco do outro ou eu) continua "quem apanha decide" (defesa justa).
    local Ev = D.bonDe[vitima]
    if Ev then
      local meu = (D.eu and atacante == D.eu) or (D.meus and D.meus[atacante]) or (D.npcMeus and D.npcMeus[atacante])
      local d = co_num(dano) or 0
      if not meu or not Ev.k or d <= 0 then game.reg0 = 0; return end
      CO.bl_golpe_enviar(Ev.k, d, CO.bl_cod_matador(atacante))
      game.reg0 = CO.golpe_local(vitima, d)                -- v132
      Ev.bVida = nil
      return
    end
    if D.bonCav[vitima] then game.reg0 = 0; return end
    -- soldado meu atingido por um boneco: o PC do atacante decide e manda (campo 33)
    local puppet = (D.bon and atacante == D.bon) or D.bonDe[atacante] or D.bonCav[atacante]
    if puppet then game.reg0 = 0; return end
  elseif D.bon and atacante == D.bon then
    game.reg0 = 0                                     -- v116: duelo: o golpe dele vem do PC dele (campo 23)
  end
end

-- v115b: golpe de um agente meu no boneco do soldado k (agente no PC dele): vai no campo 33 por 2 s
function CO.bl_golpe_enviar(k, dano, cod)
  local D = CO.dl
  D.golpesOut = D.golpesOut or {}
  D.golpeSeq = ((D.golpeSeq or 0) + 1) % 1000000
  -- v116: k = "j" = o outro jogador (o agente dele la)
  D.golpesOut[#D.golpesOut + 1] = { t = getTime(), txt = string.format("%d.%s.%d.%s", D.golpeSeq, tostring(k), math.floor(dano + 0.5), tostring(cod or "")) }
  D.nGolpesEnv = (D.nGolpesEnv or 0) + 1
end

-- v115b: golpes que o outro PC deu nos MEUS soldados (campo 33): aplica cada um uma vez, de quem bateu (o boneco
-- dele aqui), para a morte e o XP irem para a mesma pessoa
function CO.bl_golpes_aplicar(txt)
  local D = CO.dl
  local agora = getTime()
  D.golpesVistos = D.golpesVistos or {}
  for id, k, d, cod in tostring(txt or ""):gmatch("(%d+)%.([%djJ]+)%.(%d+)%.(%w*)") do
    if not D.golpesVistos[id] then
      D.golpesVistos[id] = agora
      local euAlvo, passou = (k == "j" or k == "J"), (k == "J")
      k, d = euAlvo and D.eu or tonumber(k), tonumber(d)
      -- v116: golpe em MIM: se eu estava defendendo agora ha pouco e o meu boneco la ainda nao mostrava a defesa, a
      -- defesa vale e o golpe nao conta. "J" = la o boneco ja defendia e o golpe passou mesmo assim: vale
      local defendi = euAlvo and (D.ko or (not passou and agora - (D.defT or -1e9) < CO.BL_DEF_JANELA))
      if euAlvo and defendi then D.nGolpesDef = (D.nGolpesDef or 0) + 1 end
      if k and k >= 0 and d and d > 0 and not defendi and
         (euAlvo or (D.meus and D.meus[k]) or (D.npcMeus and D.npcMeus[k])) then
        local okV, vivo = pcall(game.agent_is_alive, k)
        if okV and vivo == true then
          local quem
          if cod == "j" then quem = D.bon
          else
            local n = tonumber(cod:match("^m(%d+)$") or "")
            quem = n and D.bons and D.bons[n] and D.bons[n].a
          end
          if quem then
            local okQ, vq = pcall(game.agent_is_alive, quem)
            if not (okQ and vq == true) then quem = nil end
          end
          D.golpeAceito = { [k] = true }
          pcall(game.agent_deliver_damage_to_agent, quem or k, k, d)
          D.golpeAceito = nil
          D.nGolpesRec = (D.nGolpesRec or 0) + 1
        end
      end
    end
  end
  if agora - (D.golpesLimpoT or 0) > 5000 then
    D.golpesLimpoT = agora
    for id, t in pairs(D.golpesVistos) do if agora - t > 10000 then D.golpesVistos[id] = nil end end
  end
end

-- v107: quem matou, num codigo que o outro PC entende: "j" = eu (la: o meu boneco), "e" = o outro jogador (o boneco
-- dele aqui), "m<id>" = soldado meu (la: o boneco dele), "o<id>" = boneco de um soldado dele (la: o proprio soldado)
function CO.bl_cod_matador(m)
  local D = CO.dl
  m = co_num(m)
  if not m or m < 0 then return "" end
  if D.eu and m == D.eu then return "j" end
  if D.bon and m == D.bon then return "e" end
  if (D.meus and D.meus[m]) or (D.npcMeus and D.npcMeus[m]) then return "m" .. m end
  local E = D.bonDe and D.bonDe[m]
  if E and E.k then return "o" .. E.k end
  return ""
end

-- alguem caiu. ferido = 1: nocauteado (v98: meus soldados: ferido ou morto como no servidor)
-- v107: matador = quem derrubou; vai na mensagem (campo 32) para o outro PC dar a morte/XP a mesma pessoa
function coop_dl_caiu(agente, ferido, matador)
  local D = CO.dl
  if not D then return end
  agente = co_num(agente)
  if D.batalha and agente then
    local chave
    if D.eu and agente == D.eu then chave = "j"
    elseif (D.meus and D.meus[agente]) or (D.npcMeus and D.npcMeus[agente]) then chave = tostring(agente) end
    if chave then
      D.mortes = D.mortes or {}
      D.mortes[chave] = { c = CO.bl_cod_matador(matador), t = getTime() }
    end
  end
  if D.eu and agente == D.eu then D.caiu, D.ko = true, true end
  if D.batalha and D.meus and agente and D.meus[agente] then
    local tr = D.meus[agente]
    D.meus[agente] = nil
    local ali = D.aliA and D.aliA[agente]                    -- v129: aliado: as baixas nao sao minhas
    local B = ali and D.aliBaixas or D.baixas
    local chance = ali and 25 or math.min(85, 25 + 4 * (D.cir or 0))
    if co_num(ferido) == 1 or math.random(1, 100) <= chance then
      B.f[tr] = (B.f[tr] or 0) + 1
    else
      B.m[tr] = (B.m[tr] or 0) + 1
    end
  elseif D.npcMeus and agente and D.npcMeus[agente] then
    -- v106: soldado do NPC (no PC do dono): ferido pelo motor ou 25% (o grupo NPC nao tem cirurgiao aqui)
    local tr = D.npcMeus[agente]
    D.npcMeus[agente] = nil
    local B = D.npcBaixas
    if co_num(ferido) == 1 or math.random(1, 100) <= 25 then
      B.f[tr] = (B.f[tr] or 0) + 1
    else
      B.m[tr] = (B.m[tr] or 0) + 1
    end
  end
end

-- Tab: duelo = desistir (perde o duelo, sem outra punicao, como no servidor). Depois do fim: sai na hora.
-- v98: batalha: reg0 = 2 = o jogo pergunta "recuar?" (resposta em coop_dl_fugir)
function coop_dl_tab()
  game.reg0 = 0
  local D = CO.dl
  if not D then game.reg0 = 1; return end
  local agora = getTime()
  if D.sairT then D.sairT = agora; return end
  -- v105: Alt+Tab para voltar a janela do jogo chega aqui como Tab: ignora o Tab logo depois de o jogo voltar
  if D.voltouT and agora - D.voltouT < 1500 then
    CO.dl_log("batalha: Tab ignorado (o jogo acabou de voltar para a janela: Alt+Tab)")
    return
  end
  D.caixaT = agora
  -- v101: duelo e batalha: reg0 = 2 = a caixa "Tem certeza que quer fugir?" (a da versao do servidor; resposta em
  -- coop_dl_fugir). Sem o outro na arena ainda: sai na hora
  if D.bon then
    game.reg0 = 2
  else
    D.st = 4
    CO.dl_fim(agora, -9, "cancelou")
  end
end

-- v98: resposta da pergunta (0 = sim). Regras do servidor: caido = sempre (perde 33%); mais tropas = sem punicao;
-- ate 20% a menos = perde 10% e 10 de moral; mais que isso = nao pode
function coop_dl_fugir(resposta)
  local D = CO.dl
  if not D or D.sairT or co_num(resposta) ~= 0 then return end
  local agora = getTime()
  -- v107: so ignora o clique que trouxe a janela de volta (Alt+Tab/clique fora); a trava de 600 ms da v105
  -- engolia os cliques normais em "Fugir"
  if D.voltouT and agora - D.voltouT < 800 then
    CO.dl_log("batalha: clique em Fugir ignorado (a janela do jogo acabou de voltar)")
    return
  end
  CO.dl_log("batalha: cliquei em Fugir" .. (D.ko and " (caido)" or ""))
  local meu = (D.papel == "host") and 0 or 1
  if not D.batalha then                              -- v101: duelo: desistir (perde o duelo, sem outra punicao)
    D.st = 3
    return CO.dl_fim(agora, 1 - meu, "fuga", meu)
  end
  local O = D.O or {}
  local meus = CO.bl_contar() + (D.ko and 0 or 1) + #D.fila + #D.reserva
  local deles = (O.vivos or 0) + (O.res or 0)
  if D.conj then
    -- v106: por TIME (o meu: eu + aliados; o outro: inimigos), e o time inteiro recua
    meu = D.meuTime
    local dele = deles
    deles = 0
    local npc
    if D.donoNpc then npc = CO.bl_contar_npc() + #D.npcFila + #D.npcRes
    else npc = (O.npcVivos or 0) + (O.npcRes or 0) end
    if D.conj.time[1 - D.lado] == meu then meus = meus + dele else deles = deles + dele end
    if D.conj.time[2] == meu then meus = meus + npc else deles = deles + npc end
  end
  local pct, moral
  local tar = D.conj and CO.TAREFA[D.conj.modo]        -- v135: o exercito nao esta aqui: recuar nao custa soldados
  if tar and D.ko and D.conj.modo == "fuga" then
    pcall(game.display_message, TR("Voce caiu: espere, " .. co_nomeJ() .. " ainda esta lutando.",
      "You have fallen: wait, " .. co_nomeJ() .. " is still fighting.",
      "Yere d\195\188\197\159t\195\188n\195\188z: bekleyin, " .. co_nomeJ() .. " h\195\162l\195\162 sava\197\159\196\177yor."), 0xFFAA33)
    return
  elseif D.ko then pct, moral = tar and 0 or 33, 0
  elseif meus > deles then pct, moral = 0, 0
  elseif meus * 5 > deles * 4 then pct, moral = 10, 10
  else
    CO.dl_log("batalha: quis recuar com " .. meus .. " contra " .. deles .. ": desvantagem demais")
    pcall(game.display_message, TR("Voce nao pode recuar: o inimigo tem muito mais tropas.",
                                   "You can't retreat: the enemy has far more troops.",
      "Geri \195\167ekilemezsiniz: d\195\188\197\159man\196\177n \195\167ok daha fazla askeri var."), 0xFF6666)
    return
  end
  if tar then pct, moral = 0, 0 end
  D.st, D.fuga = 3, pct .. "/" .. moral
  CO.dl_log("batalha: recuei (" .. meus .. " contra " .. deles .. ", perco " .. pct .. "%)")
  CO.dl_fim(agora, 1 - meu, "fuga", meu, pct, moral)
end

-- v101 (caixa prsnt_coop_pvp_fugir fora do multiplayer): reg0 = 1 no duelo, com os textos dele em s41..s44
function coop_dl_fugir_texto()
  game.reg0 = 0
  local D = CO.dl
  if not D or D.batalha then return end
  game.reg0 = 1
  game.s41 = TR("Tem certeza que quer desistir do duelo?", "Are you sure you want to give up the duel?", "D\195\188ellodan vazge\195\167mek istedi\196\159inizden emin misiniz?")
  game.s42 = TR("Se desistir, o outro jogador vence o duelo.", "If you give up, the other player wins the duel.", "Vazge\195\167erseniz d\195\188elloyu di\196\159er oyuncu kazan\196\177r.")
  game.s43 = TR("Desistir", "Give up", "Vazge\195\167")
  game.s44 = TR("Continuar lutando", "Keep fighting", "Sava\197\159maya devam et")
end

-- v106: assalto as muralhas na mesma janela. reg0 = 1: ligar a torre de cerco do jogo base; reg1 = time (daqui) de
-- quem ataca. A torre anda sozinha nos dois jogos no mesmo ritmo (nao depende de quem empurra: os bonecos daqui nao
-- empurram de verdade)
function coop_dl_cerco()
  game.reg0, game.reg1 = 0, 1
  local D = CO.dl
  if not (D and D.conj and D.conj.modo == "cerco") then return end
  game.reg0 = 1
  -- v129: quem comecou pode estar defendendo: quem ataca e o NPC
  game.reg1 = math.min(1, CO.bl_time_local(D.conj.def and 2 or D.conj.ini))   -- v115b: aliado (2) ataca junto com o meu time (0)
  if not D.cercoLog then                                                       -- v129: saia dezenas de vezes por segundo
    D.cercoLog = true
    CO.dl_log("batalha: assalto as muralhas; quem ataca e o time " .. game.reg1 .. " daqui")
  end
end

-- v101: reg0 = 1 = a caixa de fuga deve fechar (a luta acabou enquanto ela estava aberta)
function coop_dl_acabou()
  local D = CO.dl
  game.reg0 = (not D or D.sairT) and 1 or 0
end

-- v101: bandeira sobre a cabeca dos soldados (o motor desenha, como no jogo base e na versao do servidor).
-- reg0 = numero da bandeira do time (0 = a minha, 1 = a do outro), contada a partir da primeira; -1 = a padrao
function coop_dl_bandeira(time)
  game.reg0 = -1
  -- v115: agente criado pelo Lua (boneco) nasce no time 0 e so depois troca de time: o time certo vem de CO.dlTimeNovo
  if CO.dlTimeNovo then time = CO.dlTimeNovo; CO.dlTimeNovo = nil end
  game.reg1 = co_num(time) or 0
  local ia = game.const.icon_banner_01 or 46
  local icone
  -- v106: na conjunta lado a lado o time 1 daqui e so o NPC: bandeira padrao
  local D = CO.dl
  local outroAliado = D and D.conj and D.conj.time[1 - D.lado] == D.meuTime
  if co_num(time) == 1 and outroAliado then return end
  if co_num(time) == 2 and not outroAliado then return end   -- v115b: time 2 = o NPC do meu lado: bandeira padrao
  if co_num(time) == 0 then
    local ok, prop = pcall(game.troop_get_slot, 0, game.const.trp_player, CO.BAN_SLOT)
    icone = ok and CO.bandeira_icone(prop) or 0
  else
    icone = co_num(CO.ghBan) or 0
  end
  if icone > 0 then game.reg0 = icone - ia end
end

-- =====================================================================================
-- v120: TORNEIO COM 2 JOGADORES (mesma arena, mesma janela). Quem esta no torneio de uma cidade (o DONO) joga o torneio
-- do jogo base; o outro, na mesma cidade, pode entrar enquanto a proxima luta for a 1a, 2a ou 3a fase ("Join the
-- tournament." da cidade vira o pedido; o dono aceita ao clicar em "Fight in the next round."). Depois da 3a fase a
-- opcao some para o outro. Cada luta roda pelo motor da batalha na mesma janela (CO.dl com D.tn): os lutadores NPC
-- sao de verdade no PC do dono e bonecos no outro. O sorteio (participantes, times, pontos de entrada e as armas do
-- torneio da cidade, como em script_set_items_for_tournament) e feito no dono e vai na mensagem (campo 4, "tn/...");
-- os dois PCs poem os mesmos visitantes e as mesmas armas na missao coop_torneio (no outro PC o jogador do dono e o
-- boneco trp_coop_pvp_jogador, e vice-versa). Os times sao 100% sorteados, menos na 6a fase em diante (os dois
-- sempre em times diferentes). O dono decide o fim (um so time de pe, ou os dois jogadores caidos), escolhe quem
-- passa como script_end_tournament_fight (time vencedor, nocautes, prioridade) e manda a lista ("tnr/..."). Entre
-- as lutas, com os dois ainda no torneio, os dois veem a aposta (prsnt_coop_tn_aposta; 15 s sem apostar = sem
-- aposta); a luta seguinte comeca quando os dois terminaram. Se um sai, o outro segue sozinho no torneio do jogo
-- base (no proprio PC). Quem entrou atrasado ganha 10% a menos do premio por fase perdida (coop_tn_premio).
-- Batimento: "|tn|papel:cidade:fase:estado:seq:parceiro:fechado[:lista]" (papel d = dono, j = entrou; estado solo,
-- pede, ap = apostando, pronto, luta).
-- =====================================================================================
CO.TN_FASE_MAX = 2              -- o outro entra se a proxima luta for a fase 1, 2 ou 3 ($g_tournament_cur_tier 0..2)
CO.TN_APOSTA = 15000            -- ms para apostar (v120e: 15 s)
CO.TN_ESPERA = 20000            -- ms esperando o outro (aposta, sorteio, entrada)
CO.TN_SEM_OUTRO = 25000         -- ms com o outro sem entrar na arena: o boneco dele cai
CO.TN_FINAL = 6                 -- a partir desta fase os dois jogadores ficam sempre em times diferentes
-- armas do torneio por faccao original da cidade (o menu town_tournament do jogo base): {cavalo, lanca, espada,
-- machado, arco, dardo, arco a cavalo, besta}; a = roupa, h = elmo; uma linha por indice da cidade na faccao (modulo)
CO.TN_ARMAS = {
  fac_kingdom_1 = { a = "itm_arena_armor_red", h = "itm_tourney_helm_red", { 40, 80, 50, 20, 0, 0, 0, 0 },
    { 100, 100, 0, 0, 0, 0, 0, 0 }, { 100, 0, 100, 0, 0, 0, 0, 0 }, { 40, 80, 50, 20, 40, 0, 0, 0 } },
  fac_kingdom_2 = { a = "itm_arena_armor_red", h = "itm_steppe_helmet_red", { 40, 80, 50, 20, 0, 0, 0, 0 },
    { 100, 50, 0, 0, 0, 20, 30, 0 }, { 100, 0, 50, 0, 0, 20, 30, 0 }, { 40, 80, 50, 20, 30, 0, 60, 0 } },
  fac_kingdom_3 = { a = "itm_arena_tunic_red", h = "itm_steppe_helmet_red", { 100, 0, 0, 0, 0, 40, 60, 0 },
    { 100, 50, 25, 0, 0, 30, 50, 0 } },
  fac_kingdom_4 = { a = "itm_arena_armor_red", { 0, 0, 50, 80, 0, 0, 0, 0 }, { 0, 0, 50, 80, 50, 0, 0, 0 },
    { 40, 0, 0, 100, 0, 0, 0, 0 } },
  fac_kingdom_5 = { a = "itm_arena_tunic_red", h = "itm_arena_helmet_red", { 25, 100, 60, 0, 30, 0, 30, 50 } },
  outra = { a = "itm_arena_tunic_red", h = "itm_arena_turban_red", { 100, 40, 60, 0, 30, 30, 0, 0 },
    { 50, 0, 60, 0, 30, 30, 0, 0 } },
}

-- estado do torneio do jogo base (script_coop_tn_ler), modo 0 ou 1
function CO.tn_ler(modo)
  local sc = CO.script("script_coop_tn_ler")
  if not (sc and pcall(game.call_script, sc, modo)) then return nil end
  local r = {}
  for i = 0, 7 do r[i] = co_num(game["reg" .. i]) or 0 end
  if modo == 0 then
    return { tier = r[0], arena = r[1], cidade = r[2], nTimes = r[3], tamTime = r[4], aposta = r[5],
             ultAposta = r[6], ganho = r[7] }
  end
  return { mt = r[0], fac = r[1], idx = r[2], nPart = r[3], euDentro = (r[4] == 1), outroDentro = (r[5] == 1),
           ouro = r[6], venceu = r[7] }
end

-- modo 0 = resultado da luta (fase, meu time venceu); 1 = entrei no torneio do outro (fase); 2 = comeca uma luta
function CO.tn_definir(modo, fase, venceu)
  local sc = CO.script("script_coop_tn_definir")
  return sc ~= nil and pcall(game.call_script, sc, modo, fase or 0, venceu or 0)
end

-- tropa da lista de participantes, eu e o boneco do outro jogador
function CO.tn_tropas()
  return CO.id("ID_troops.py", "trp_tournament_participants"), game.const.trp_player,
         CO.id("ID_troops.py", "trp_coop_pvp_jogador")
end

function CO.tn_lista_ler()
  local TP = CO.tn_tropas()
  local L = {}
  for s = 0, 63 do
    local ok, tr = pcall(game.troop_get_slot, 0, TP, s)
    tr = ok and co_num(tr) or -1
    if tr >= 0 then L[#L + 1] = tr end
  end
  return L
end

-- grava a lista; troca = a lista do outro PC (la ele e o jogador e eu sou o boneco)
function CO.tn_lista_gravar(L, troca)
  local TP, J, B = CO.tn_tropas()
  for s = 0, 63 do
    local tr = L[s + 1] or -1
    if troca then
      if tr == J then tr = B elseif tr == B then tr = J end
    end
    pcall(game.troop_set_slot, TP, s, tr)
  end
end

function CO.tn_lista_de(txt)
  local L = {}
  for v in tostring(txt or ""):gmatch("%d+") do L[#L + 1] = tonumber(v) end
  return L
end

function CO.tn_texto()
  local T = CO.tn
  if not T then return "" end
  local s = string.format("|tn|%s:%d:%d:%s:%d:%d:%d", T.papel, T.cidade or -1, T.tier or 0, T.estado or "solo",
    T.seq or 0, T.parceiro and 1 or 0, T.fechado and 1 or 0)
  if T.papel == "d" and T.parceiro and T.lista then s = s .. ":" .. T.lista end
  return s
end

-- o torneio do outro jogador (do batimento dele)
function CO.tn_outro()
  local t = ler("coop_in.txt")
  if not t then return nil end
  local p, c, f, e, s, pa, fe, resto = t:match("|tn|(%a):(%-?%d+):(%-?%d+):(%a+):(%d+):(%d):(%d)([^|\r\n]*)")
  if not p then return nil end
  return { papel = p, cidade = tonumber(c), tier = tonumber(f), estado = e, seq = tonumber(s) or 0,
           parceiro = (pa == "1"), fechado = (fe == "1"), lista = resto:match("^:([%d%.]+)") }
end

function CO.tn_conectado()
  local ok, c = pcall(CO.conexao_ok)
  return not (ok and c == false)
end

function CO.tn_embaralhar(L)
  for i = #L, 2, -1 do
    local j = math.random(1, i)
    L[i], L[j] = L[j], L[i]
  end
  return L
end

-- (opcao "Join the tournament." da cidade) 0 = a do jogo base; 1 = some (o outro esta no torneio daqui e passou da
-- 3a fase, ou ja tem parceiro); 2 = entrar no torneio do outro jogador
function CO.tn_opcao()
  local o = CO.tn_outro()
  if not (o and o.papel == "d" and CO.tn_conectado()) then return 0 end
  if CO.tn and CO.tn.papel == "j" then return 1 end
  local E0 = CO.tn_ler(0)
  if not (E0 and o.cidade == E0.cidade) then return 0 end
  if o.estado == "solo" and not o.parceiro and not o.fechado and o.tier <= CO.TN_FASE_MAX then return 2 end
  return 1
end

function coop_tn_opcao()
  local ok, r = pcall(CO.tn_opcao)
  game.reg0 = (ok and r) or 0
end

-- (quem entra) pede ao dono; reg0 = 1 abre a espera (s12)
function coop_tn_juntar()
  local ok, r = pcall(function()
    if CO.tn_opcao() ~= 2 then return 0 end
    local E0, o = CO.tn_ler(0), CO.tn_outro()
    if not (E0 and o) then return 0 end
    CO.tn = { papel = "j", cidade = E0.cidade, estado = "pede", seq = 0, tier = o.tier }
    CO.espera, CO.esperaT, CO.esperaResp = "tn", getTime(), nil
    CO.hb_escrever()
    local nome = co_nomeJ()
    game.s12 = TR("Esperando " .. nome .. " comecar a proxima luta do torneio...",
                  "Waiting for " .. nome .. " to start the next fight of the tournament...",
                  nome .. " oyuncusunun turnuvan\196\177n sonraki d\195\182v\195\188\197\159\195\188n\195\188 ba\197\159latmas\196\177 bekleniyor...")
    log("torneio: pedi para entrar no torneio de " .. nome .. " (fase " .. (o.tier + 1) .. ")")
    return 1
  end)
  if not ok then log("torneio: erro ao pedir para entrar: " .. tostring(r)) end
  game.reg0 = (ok and r) or 0
end

-- (quem entra, na tela de espera) o dono aceitou? reg0 = 1 fecha; reg1 = 6 abre o menu do torneio
function CO.tn_espera_tick()
  local T = CO.tn
  if not (T and T.papel == "j") then CO.espera, game.reg0 = nil, 1; return end
  local o = CO.tn_outro()
  local agora = getTime()
  local valido = o and o.papel == "d" and o.cidade == T.cidade and not o.fechado and CO.tn_conectado()
  if valido and o.parceiro and o.estado == "ap" and o.lista then
    -- aceito: a lista do dono (com ele e eu trocados) e a fase vao para o torneio do jogo base aqui
    local L = CO.tn_lista_de(o.lista)
    CO.tn_lista_gravar(L, true)
    CO.tn_definir(1, o.tier, -1)
    local _, _, B = CO.tn_tropas()
    pcall(game.troop_set_name, B, co_nomeJ())
    T.parceiro, T.entrouFase, T.tier, T.seq, T.estado = true, o.tier + 1, o.tier, o.seq, "ap"
    CO.espera, game.reg0, game.reg1 = nil, 1, 6
    CO.hb_escrever()
    log("torneio: " .. co_nomeJ() .. " me aceitou; entro na fase " .. T.entrouFase .. " (" .. #L .. " participantes)")
    return
  end
  if (not valido or (not o.parceiro and o.tier > CO.TN_FASE_MAX)) and agora - (CO.esperaT or agora) > 3000 then
    pcall(game.display_message, TR(co_nomeJ() .. " nao esta mais no torneio.", co_nomeJ() .. " is no longer in the tournament.",
      co_nomeJ() .. " art\196\177k turnuvada de\196\159il."), 0xFFAA33)
    log("torneio: " .. co_nomeJ() .. " saiu do torneio antes de me aceitar")
    CO.tn, CO.espera, game.reg0 = nil, nil, 1
    CO.hb_escrever()
  end
end

-- (dono, "Fight in the next round.") reg0 = 1: a aposta dos dois (o outro pediu para entrar, ou ja esta comigo)
function CO.tn_lutar()
  local T = CO.tn
  if not (T and T.papel == "d") then return false end
  if T.parceiro then return true end
  local o = CO.tn_outro()
  local E0 = CO.tn_ler(0)
  if not (o and E0 and o.papel == "j" and o.estado == "pede" and o.cidade == T.cidade and not T.fechado and
          E0.tier <= CO.TN_FASE_MAX and CO.tn_conectado()) then return false end
  -- o outro entra no lugar de um lutador NPC sorteado (a lista tem 64 lugares)
  local TP, J, B = CO.tn_tropas()
  local livres, npcs = 0, {}
  for s = 0, 63 do
    local okS, tr = pcall(game.troop_get_slot, 0, TP, s)
    tr = okS and co_num(tr) or -1
    if tr < 0 then livres = livres + 1 elseif tr ~= J and tr ~= B then npcs[#npcs + 1] = s end
  end
  -- v120i (pedido do usuario): SEMPRE no lugar de um NPC, mesmo com vaga livre (da 2a fase em diante a lista tem 32,
  -- 16... e o outro entrava numa vaga nova: 33, 17... e a divisao por 2 de cada fase nao chegava aos 2 da final)
  if #npcs > 0 then pcall(game.troop_set_slot, TP, npcs[math.random(1, #npcs)], -1) end
  local sa = CO.script("script_add_tournament_participant")
  if not (sa and pcall(game.call_script, sa, B)) then return false end
  pcall(game.troop_set_name, B, co_nomeJ())
  T.parceiro, T.bFase, T.tier = true, E0.tier + 1, E0.tier
  T.lista = table.concat(CO.tn_lista_ler(), ".")
  T.seq = (T.seq or 0) + 1
  T.estado, T.apT, T.apostou, T.apostaV, T.stTxt = "ap", getTime(), (E0.ultAposta == E0.tier), nil, nil
  CO.hb_escrever()
  pcall(game.display_message, TR(co_nomeJ() .. " entrou no torneio.", co_nomeJ() .. " joined the tournament.",
    co_nomeJ() .. " turnuvaya kat\196\177ld\196\177."), 0xFFAA33)
  log("torneio: aceitei " .. co_nomeJ() .. " no torneio (entra na fase " .. T.bFase .. ", no lugar de um NPC; " ..
    #CO.tn_lista_ler() .. " na lista)")
  return true
end

function coop_tn_lutar()
  local ok, r = pcall(CO.tn_lutar)
  if not ok then log("torneio: erro ao aceitar o outro jogador: " .. tostring(r)) end
  game.reg0 = (ok and r) and 1 or 0
end

-- (menu town_tournament, os dois PCs) reg0 = 1: abrir a aposta dos dois
function CO.tn_menu()
  local E0, E1 = CO.tn_ler(0), CO.tn_ler(1)
  if not (E0 and E1) then return 0 end
  local T = CO.tn
  if not E1.euDentro or E1.nPart <= 1 then
    -- o torneio acabou para mim (perdi ou venci)
    if T then
      if T.papel == "j" and T.entrouFase and E1.euDentro then CO.tnPremio = { fase = T.entrouFase, cidade = T.cidade } end
      log("torneio: acabou para mim (" .. (E1.euDentro and "venci" or "fui eliminado") .. "; " .. tostring(E1.nPart) ..
        " na lista)")
      CO.tn = nil
      CO.hb_escrever()
    end
    return 0
  end
  if not T or T.cidade ~= E0.cidade then
    T = { papel = "d", cidade = E0.cidade, estado = "solo", seq = 0 }
    CO.tn = T
    log("torneio: estou no torneio de " .. co_nome_party(E0.cidade) .. " (fase " .. (E0.tier + 1) .. ")")
  end
  T.tier = E0.tier
  local o = CO.tn_outro()
  if T.parceiro then
    local vivo = E1.outroDentro and o and o.cidade == T.cidade and CO.tn_conectado()
    if vivo then
      T.estado, T.apT, T.apostou, T.apostaV, T.stTxt = "ap", getTime(), (E0.ultAposta == E0.tier), nil, nil
      if T.papel == "d" then
        T.seq = (T.seq or 0) + 1
        T.lista = table.concat(CO.tn_lista_ler(), ".")
      end
      CO.hb_escrever()
      return 1
    end
    T.parceiro, T.fechado = false, true
    local nome = co_nomeJ()
    if not E1.outroDentro then
      pcall(game.display_message, TR(nome .. " foi eliminado do torneio.", nome .. " has been eliminated from the tournament.",
        nome .. " turnuvadan elendi."), 0xFFAA33)
    else
      pcall(game.display_message, TR(nome .. " saiu do torneio.", nome .. " left the tournament.",
        nome .. " turnuvadan ayr\196\177ld\196\177."), 0xFFAA33)
    end
    log("torneio: " .. nome .. (E1.outroDentro and " saiu" or " foi eliminado") .. "; sigo sozinho")
  end
  -- sozinho: o boneco do outro jogador sai da lista (o torneio segue como no jogo base)
  if E1.outroDentro then
    local L, _, _, B = CO.tn_lista_ler(), CO.tn_tropas()
    local N = {}
    for _, tr in ipairs(L) do if tr ~= B then N[#N + 1] = tr end end
    CO.tn_lista_gravar(N, false)
  end
  T.estado = "solo"
  CO.hb_escrever()
  if T.papel == "d" and not T.fechado and o and o.papel == "j" and o.estado == "pede" and o.cidade == T.cidade and
     E0.tier <= CO.TN_FASE_MAX then
    -- v120c: o outro pediu para entrar: aceito na hora (a aposta dos dois abre); antes era preciso clicar em lutar
    if CO.tn_lutar() then return 1 end
  end
  return 0
end

-- v120c (missao do torneio do jogo base, a cada 1 s): estou na 1a fase sozinho e o outro jogador pediu para entrar:
-- a luta recomeca. Os lutadores (o jogo base tirou da lista ao sortear) e eu voltamos para a lista, a fase volta para
-- a 1a, e a missao acaba (reg0 = 1); no menu do torneio o pedido e aceito e os dois apostam e lutam juntos
function coop_tn_reiniciar()
  game.reg0 = 0
  local ok, err = pcall(function()
    local T = CO.tn
    if not (T and T.papel == "d" and not T.parceiro and not T.fechado) or CO.dl then return end
    local o = CO.tn_outro()
    if not (o and o.papel == "j" and o.estado == "pede" and o.cidade == T.cidade and CO.tn_conectado()) then return end
    local E0 = CO.tn_ler(0)
    if not (E0 and E0.tier == 1) then return end     -- (a luta ja comecou: cur_tier 1 = a 1a fase)
    local sa = CO.script("script_add_tournament_participant")
    if not sa then return end
    local TP, P, B = CO.tn_tropas()
    -- v120d: EU primeiro (no 1o teste os lutadores enchiam a lista antes e eu ficava de fora = eliminado)
    local function livre()
      for s = 0, 63 do
        local okS, tr = pcall(game.troop_get_slot, 0, TP, s)
        if okS and co_num(tr) == -1 then return s end
      end
      return nil
    end
    local function tem(x)
      for s = 0, 63 do
        local okS, tr = pcall(game.troop_get_slot, 0, TP, s)
        if okS and co_num(tr) == x then return true end
      end
      return false
    end
    if not tem(P) then
      local s = livre()
      pcall(game.troop_set_slot, TP, s or 0, P)
    end
    local na, nf = 0, 0
    pcall(function()
      for a in game.agentsIt() do
        local okH, h = pcall(game.agent_is_human, a)
        if okH and h == true then
          local okT, tr = pcall(game.agent_get_troop_id, 0, a)
          tr = okT and co_num(tr) or -1
          if tr >= 0 and tr ~= P and tr ~= B then
            local s = livre()
            if s then pcall(game.troop_set_slot, TP, s, tr); na = na + 1 else nf = nf + 1 end
          end
        end
      end
    end)
    if not tem(P) then pcall(game.troop_set_slot, TP, 0, P) end
    local nl = #CO.tn_lista_ler()
    log(string.format("torneio: recomeco: eu %s na lista, %d lutador(es) de volta, %d sem lugar, %d na lista",
      tem(P) and "estou" or "NAO estou", na, nf, nl))
    CO.tn_definir(0, 0, -1)
    T.tier = 0
    pcall(game.display_message, TR(co_nomeJ() .. " entrou no torneio: a 1a fase recomeca com os dois.",
      co_nomeJ() .. " joined the tournament: round 1 starts over with both of you.",
      co_nomeJ() .. " turnuvaya kat\196\177ld\196\177: 1. tur ikinizle yeniden ba\197\159l\196\177yor."), 0xFFAA33)
    log("torneio: " .. co_nomeJ() .. " pediu para entrar na 1a fase: a luta recomeca (" .. na .. " lutador(es) de volta a lista)")
    return true
  end)
  if not ok then log("torneio: erro ao recomecar a 1a fase: " .. tostring(err)) end
  game.reg0 = (ok and err == true) and 1 or 0         -- (o CO.tn_ler mexe no reg0: so o resultado vale)
end

function coop_tn_menu()
  local ok, r = pcall(CO.tn_menu)
  if not ok then log("torneio: erro no menu do torneio: " .. tostring(r)) end
  game.reg0 = (ok and r) or 0
end

-- (desistir do torneio) o outro segue sozinho
function coop_tn_sair()
  if CO.tn then
    log("torneio: desisti do torneio")
    if CO.tn.papel == "j" and CO.tn.entrouFase then CO.tnPremio = nil end
    CO.tn = nil
    CO.hb_escrever()
  end
end

-- (menu town_tournament_won) premio de quem entrou atrasado: 10% a menos por fase perdida. reg0 = premio novo
function coop_tn_premio(v)
  v = co_num(v) or 200
  game.reg0 = v
  local P = CO.tnPremio
  CO.tnPremio = nil
  if not (P and P.fase and P.fase > 1) then return end
  local novo = math.max(0, math.floor(v * (1 - 0.1 * (P.fase - 1)) + 0.5))
  game.reg0 = novo
  log("torneio: premio " .. v .. " -> " .. novo .. " (entrei na fase " .. P.fase .. ")")
end

-- ---------- aposta entre as lutas (prsnt_coop_tn_aposta) ----------
function CO.tn_aposta_status(agora)
  local T = CO.tn
  if not T.apostou then
    local falta = math.max(0, math.ceil((CO.TN_APOSTA - (agora - (T.apT or agora))) / 1000))
    return TR("(" .. falta .. " s para apostar)", "(" .. falta .. " s to bet)", "(Bahis i\195\167in " .. falta .. " sn)")
  end
  if T.estado == "luta" then
    return TR("Preparando a proxima luta...", "Preparing the next fight...", "Sonraki d\195\182v\195\188\197\159 haz\196\177rlan\196\177yor...")
  end
  local nome = co_nomeJ()
  return TR("Esperando " .. nome .. "...", "Waiting for " .. nome .. "...", nome .. " bekleniyor...")
end

-- textos da tela (como o menu tournament_bet): s20 as chances, s21..s26 as opcoes, s27 a linha de baixo; reg1 = opcoes
function coop_tn_aposta_abrir()
  game.reg1 = 0
  local T = CO.tn
  if not T then game.s20, game.s27 = "", ""; return end
  local ok, err = pcall(function()
    local E0, E1 = CO.tn_ler(0), CO.tn_ler(1)
    local sw = CO.script("script_get_win_amount_for_tournament_bet")
    local odds = 100
    if sw and pcall(game.call_script, sw) then odds = co_num(game.reg0) or 100 end
    local bm, bd, best = 1, 1, 1e9
    for m = 1, 49 do
      for d = 1, 49 do
        local dif = math.abs(odds - math.floor(100 * m / d))
        if dif < best then best, bm, bd = dif, m, d end
      end
    end
    local txt = TR("As chances contra voce sao de " .. bm .. " para " .. bd .. ".",
                   "The odds against you are " .. bm .. " to " .. bd .. ".",
                   "Aleyhinize bahis oran\196\177: " .. bm .. "'e " .. bd .. ".")
    local ap = E0 and E0.aposta or 0
    if ap > 0 then
      local w = ap + (E0.ganho or 0)
      txt = txt .. TR(" Voce ja apostou " .. ap .. " dinares em si mesmo e, se vencer, ganhara " .. w .. " dinares.",
                      " You have already bet " .. ap .. " denars on yourself, and if you win, you will earn " .. w .. " denars.",
                      " Kendinize zaten " .. ap .. " dinar yat\196\177rd\196\177n\196\177z; kazan\196\177rsan\196\177z " .. w .. " dinar alacaks\196\177n\196\177z.")
    end
    if not T.apostou then
      txt = txt .. TR(" Quanto quer apostar?", " How much do you want to bet?", " Ne kadar yat\196\177rmak istiyorsunuz?")
    end
    game.s20 = txt
    local mask, ouro = 0, (E1 and E1.ouro) or 0
    if not T.apostou then
      for i, v in ipairs({ 100, 50, 20, 10, 5 }) do
        game["s" .. (20 + i)] = TR(v .. " dinares.", v .. " denars.", v .. " dinar.")
        if ouro >= v then mask = mask + ({ 1, 2, 4, 8, 16 })[i] end
      end
      game.s26 = TR("Nao apostar.", "Don't bet.", "Bahis yapma.")
      mask = mask + 32
    end
    T.stTxt = CO.tn_aposta_status(getTime())
    game.s27 = T.stTxt
    game.reg1 = mask
  end)
  if not ok then log("torneio: erro ao abrir a aposta: " .. tostring(err)); game.reg1 = 0 end
end

function coop_tn_apostar(v)
  local T = CO.tn
  if not T or T.apostou then return end
  v = co_num(v) or 0
  if v > 0 then
    local sc = CO.script("script_tournament_place_bet")
    if not (sc and pcall(game.call_script, sc, v)) then v = 0 end
  end
  T.apostou, T.apostaV = true, v
  log("torneio: " .. ((v > 0) and ("apostei " .. v .. " dinares") or "nao apostei") .. " na fase " .. ((T.tier or 0) + 1))
end

-- novo CO.dl para uma luta do torneio (como CO.dl_preparar na batalha, sem tropas minhas)
function CO.tn_dl_novo(dono)
  escrever(CO.DL_IN, "")
  local P = game.const.trp_player
  game.str_store_troop_name(5, P)
  CO.dl = { papel = dono and "host" or "join", st = 0, venc = -9, t0 = getTime(), eq = CO.meu_eq(),
            hab = CO.dl_hab_texto(P), nome = CO.dl_limpo(game.s5), linhas = {}, batalha = true }
  local D = CO.dl
  D.lado = dono and 0 or 1
  D.meuTime = D.lado
  local okF, face = pcall(face_ler, 0)
  D.face = (okF and face and face:match("^[%xx]+$")) and face or ""
  local okS, sexo = pcall(game.troop_get_type, 0, P)
  D.sexo = (okS and co_num(sexo)) or 0
  D.reserva, D.fila, D.cir = {}, {}, 0
  D.baixas, D.npcBaixas = { m = {}, f = {} }, { m = {}, f = {} }
  D.meus, D.bons, D.bonDe, D.bonCav, D.matar, D.mortosK, D.mortes = {}, {}, {}, {}, {}, {}, {}
  D.npcMeus = {}
  D.tn = { dono = dono }
  return D
end

-- (dono) sorteia a proxima luta como o tournament_join_next_fight do jogo base, com os dois jogadores sempre nela
function CO.tn_rodada()
  local E0, E1 = CO.tn_ler(0), CO.tn_ler(1)
  if not (E0 and E1) then error("sem o estado do torneio") end
  local TP, J, B = CO.tn_tropas()
  local nT, tam = E0.nTimes, E0.tamTime
  if nT <= 0 or tam <= 0 then
    local sc = CO.script("script_get_random_tournament_team_amount_and_size")
    if sc and pcall(game.call_script, sc) then nT, tam = co_num(game.reg0) or 2, co_num(game.reg1) or 1 end
  end
  nT, tam = math.max(2, math.min(4, nT or 2)), math.max(1, math.min(8, tam or 1))
  local resto = 0
  for s = 0, 63 do
    local ok, tr = pcall(game.troop_get_slot, 0, TP, s)
    tr = ok and co_num(tr) or -1
    if tr == J or tr == B then pcall(game.troop_set_slot, TP, s, -1) elseif tr >= 0 then resto = resto + 1 end
  end
  local L = { J, B }
  local sr = CO.script("script_get_random_tournament_participant")
  while #L < nT * tam and resto > 0 and sr and pcall(game.call_script, sr) do
    resto = resto - 1
    local tr = co_num(game.reg0) or -1
    if tr >= 0 then L[#L + 1] = tr end
  end
  CO.tn_embaralhar(L)
  local R = { scn = E0.arena, fase = E0.tier + 1, ent = {}, itens = {}, n = #L }
  R.final = R.fase >= CO.TN_FINAL
  local times = CO.tn_embaralhar({ 0, 1, 2, 3 })
  local timeDe, k = {}, 1
  for ti = 1, nT do
    local t = times[ti]
    local offs = CO.tn_embaralhar({ 0, 1, 2, 3, 4, 5, 6, 7 })
    for i = 1, tam do
      local tr = L[k]
      if not tr then break end
      local e = t * 8 + offs[i]
      R.ent[e], timeDe[e] = tr, t
      if tr == J then R.eA = e elseif tr == B then R.eB = e end
      k = k + 1
    end
  end
  -- ultima fase: os dois jogadores sempre em times diferentes (troca o outro com alguem de outro time)
  if R.final and R.eA and R.eB and timeDe[R.eA] == timeDe[R.eB] then
    local cands = {}
    for e in pairs(R.ent) do if timeDe[e] ~= timeDe[R.eA] then cands[#cands + 1] = e end end
    if #cands > 0 then
      local e2 = cands[math.random(1, #cands)]
      R.ent[R.eB], R.ent[e2] = R.ent[e2], R.ent[R.eB]
      R.eB = e2
    end
  end
  if not (R.eA and R.eB) then error("os dois jogadores nao entraram na luta") end
  local A = CO.tn_armas(E1.fac, E1.idx)
  for e in pairs(R.ent) do R.itens[e] = CO.tn_itens(A, e) end
  local tA, tB = math.floor(R.eA / 8), math.floor(R.eB / 8)
  log(string.format("torneio: fase %d: %d times de %d (%d lutadores); eu no time %d, %s no time %d%s", R.fase, nT, tam,
    #L, tA, co_nomeJ(), tB, R.final and " (ultima fase: sempre inimigos)" or ""))
  return R
end

-- armas do torneio da cidade (faccao original e indice da cidade nela)
function CO.tn_armas(fac, idx)
  local G
  for nome, g in pairs(CO.TN_ARMAS) do
    if nome ~= "outra" and CO.id("ID_factions.py", nome) == fac then G = g end
  end
  G = G or CO.TN_ARMAS.outra
  return { p = G[((idx or 0) % #G) + 1], a = G.a, h = G.h }
end

-- itens de um ponto de entrada (script_set_items_for_tournament do jogo base)
function CO.tn_itens(A, e)
  local P, t, L = A.p, math.floor(e / 8), {}
  local function add(n, mais)
    local id = CO.id("ID_items.py", n)
    if id then L[#L + 1] = id + (mais or 0) end
  end
  local cav = math.random(0, 99) < P[1]
  if cav then add("itm_practice_horse") end
  local total = P[3] + P[4] + P[8]
  local cur = cav and (total + P[2] + P[6] + P[7]) or (total + P[5])
  local r = (cur > 0) and math.random(0, cur - 1) or 0
  r = r - P[3]
  if r < 0 then
    if math.random(0, 99) < 50 then add("itm_practice_sword"); add("itm_arena_shield_red", t)
    else add("itm_heavy_practice_sword") end
  else
    r = r - P[4]
    if r < 0 then add("itm_practice_axe"); add("itm_arena_shield_red", t)
    else
      r = r - P[8]
      if r < 0 then add("itm_practice_sword"); add("itm_practice_crossbow"); add("itm_practice_bolts")
      elseif not cav then
        r = r - P[5]
        if r < 0 then add("itm_practice_bow"); add("itm_practice_arrows"); add("itm_practice_dagger") end
      else
        r = r - P[2]
        if r < 0 then add("itm_practice_lance"); add("itm_arena_shield_red", t)
        else
          r = r - P[6]
          if r < 0 then add("itm_practice_javelin"); add("itm_arena_shield_red", t)
          else
            r = r - P[7]
            if r < 0 then add("itm_practice_bow"); add("itm_practice_arrows"); add("itm_practice_dagger") end
          end
        end
      end
    end
  end
  if A.a then add(A.a, t) end
  if A.h then add(A.h, t) end
  return L
end

-- a luta na mensagem (campo 4): tn/cena/ponto do dono/ponto do outro/fase/final/lutadores/ponto.tropa,.../ponto.itens,...
function CO.tn_rodada_txt(R)
  local L, I = {}, {}
  for e, tr in pairs(R.ent) do if e ~= R.eA and e ~= R.eB then L[#L + 1] = e .. "." .. tr end end
  for e, it in pairs(R.itens) do I[#I + 1] = e .. ((#it > 0) and ("." .. table.concat(it, ".")) or "") end
  return string.format("tn/%d/%d/%d/%d/%d/%d/%s/%s", R.scn, R.eA, R.eB, R.fase, R.final and 1 or 0, R.n,
    table.concat(L, ","), table.concat(I, ","))
end

function CO.tn_rodada_ler(txt)
  local scn, eA, eB, fase, fin, n, L, I =
    tostring(txt or ""):match("^tn/(%d+)/(%d+)/(%d+)/(%d+)/(%d)/(%d+)/([%d%.,]*)/([%d%.,]*)$")
  if not scn then return nil end
  local R = { scn = tonumber(scn), eA = tonumber(eA), eB = tonumber(eB), fase = tonumber(fase), final = (fin == "1"),
              n = tonumber(n), ent = {}, itens = {} }
  for e, tr in L:gmatch("(%d+)%.(%d+)") do R.ent[tonumber(e)] = tonumber(tr) end
  for reg in I:gmatch("[^,]+") do
    local v = {}
    for x in reg:gmatch("%d+") do v[#v + 1] = tonumber(x) end
    if v[1] then
      local it = {}
      for i = 2, #v do it[#it + 1] = v[i] end
      R.itens[v[1]] = it
    end
  end
  return R
end

-- (dono) sorteia a luta, comeca a fase no jogo base e prepara a mensagem
function CO.tn_preparar_luta()
  local R = CO.tn_rodada()
  CO.tn_definir(2, R.fase - 1, 0)
  local D = CO.tn_dl_novo(true)
  D.did = "T" .. tostring(math.floor(getTime())) .. tostring(math.random(100, 999))
  D.cena = CO.tn_rodada_txt(R)
  D.tn.R = R
  CO.dl_enviar(true)
end

-- (os dois, a cada quadro da aposta) reg0 = 1/4 linha nova, 2 = para a luta, 3 = o outro saiu
function CO.tn_aposta_tick()
  local T = CO.tn
  if not (T and T.parceiro) then return 3 end
  local agora = getTime()
  local o = CO.tn_outro()
  if not T.apostou and agora - (T.apT or agora) >= CO.TN_APOSTA then
    T.apostou, T.apostaV, T.fechar = true, 0, true
    log("torneio: " .. math.floor(CO.TN_APOSTA / 1000) .. " s sem apostar: sem aposta nesta fase")
  end
  local D = CO.dl
  local sair
  if T.papel == "d" then
    local ligado = o and o.papel == "j" and o.cidade == T.cidade and CO.tn_conectado()
    if T.estado == "ap" then
      local pronto = ligado and o.estado == "pronto" and o.seq == T.seq
      if T.apostou and (pronto or agora - T.apT > CO.TN_APOSTA + 8000) then
        CO.tn_preparar_luta()
        T.estado, T.lutaT = "luta", agora
        CO.hb_escrever()
        log("torneio: os dois apostaram" .. (pronto and "" or " (cansei de esperar " .. co_nomeJ() .. ")") .. "; luta sorteada")
      elseif not ligado and agora - T.apT > CO.TN_ESPERA then
        sair = 3
      end
    elseif T.estado == "luta" and D and D.tn then
      CO.dl_enviar(false)
      CO.dl_receber(agora)
      if (D.O and D.O.t) or agora - (T.lutaT or agora) > CO.TN_ESPERA then
        if not (D.O and D.O.t) then log("torneio: " .. co_nomeJ() .. " nao respondeu a luta; vou assim mesmo") end
        D.tn.pronto, sair = true, 2
      end
    end
  else
    local ligado = o and o.papel == "d" and o.cidade == T.cidade and CO.tn_conectado()
    if ligado and o.estado == "ap" and o.seq ~= T.seq then T.seq = o.seq; CO.hb_escrever() end
    if T.estado == "ap" and T.apostou then T.estado = "pronto"; CO.hb_escrever() end
    if ligado and o.estado == "luta" and o.seq > (T.seqLuta or 0) and not D then
      D = CO.tn_dl_novo(false)
      T.seqLuta, T.estado, T.lutaT = o.seq, "luta", agora
      CO.hb_escrever()
    end
    if D and D.tn and T.estado == "luta" then
      CO.dl_enviar(false)
      CO.dl_receber(agora)
      local R = D.O and CO.tn_rodada_ler(D.O.cena)
      if R then
        D.tn.R, D.tn.pronto, sair = R, true, 2
        CO.tn_definir(2, R.fase - 1, 0)
        log(string.format("torneio: fase %d sorteada por %s; eu no time %d", R.fase, co_nomeJ(), math.floor(R.eB / 8)))
      elseif agora - (T.lutaT or agora) > CO.TN_ESPERA then
        log("torneio: a luta de " .. co_nomeJ() .. " nao chegou; sigo sozinho")
        CO.dl = nil
        sair = 3
      end
    elseif not ligado and agora - (T.apT or agora) > CO.TN_ESPERA then
      sair = 3
    end
  end
  if sair then
    if sair == 3 then
      T.parceiro, T.fechado = false, true
      if CO.dl and CO.dl.tn then CO.dl = nil end
    end
    return sair
  end
  local st = CO.tn_aposta_status(agora)
  if st ~= T.stTxt or T.fechar then
    T.stTxt = st
    game.s27 = st
    local r = T.fechar and 4 or 1
    T.fechar = nil
    return r
  end
  return 0
end

function coop_tn_aposta_tick()
  -- v120c: o resultado volta pela funcao (o sorteio chama scripts do jogo que mexem no reg0)
  local ok, err = pcall(CO.tn_aposta_tick)
  game.reg0 = (ok and tonumber(err)) or 0
  if not ok then
    log("torneio: erro na aposta: " .. tostring(err))
    if CO.tn then CO.tn.parceiro, CO.tn.fechado = false, true end
    if CO.dl and CO.dl.tn then CO.dl = nil end
    game.reg0 = 3
  end
end

-- ---------- menu coop_tn_ir ----------
-- reg0 = 0 ficar (a opcao entra na arena); 1 = ao menu do torneio (voltei da luta, ou nao ha luta)
function coop_tn_ir_init()
  game.reg0 = 1
  local D = CO.dl
  if D and D.tn and D.tn.pronto and not D.tn.entrou then game.reg0 = 0; return end
  if D and D.tn then
    local ok, err = pcall(CO.tn_depois)
    if not ok then log("torneio: erro ao voltar da luta: " .. tostring(err)); CO.dl = nil end
  end
end

-- v120f: no teste a luta acabou certo nos dois PCs, mas a missao fechou de volta ao MAPA (nao ao menu coop_tn_ir),
-- entao ninguem seguia para a proxima fase. Se estou no mapa com a luta do torneio ja jogada, reabro o coop_tn_ir
-- (o init dele faz o tn_depois e devolve ao menu do torneio). Devolve true se cuidou disso.
function CO.tn_mapa()
  local D = CO.dl
  if not (D and D.tn and D.tn.entrou and D.iniciou) then return false end
  local agora = getTime()
  if agora - (D.tnVoltaT or -1e9) > 1000 then
    D.tnVoltaN = (D.tnVoltaN or 0) + 1
    D.tnVoltaT = agora
    if D.tnVoltaN > 5 then
      log("torneio: nao consegui voltar ao menu do torneio; fim da luta assim mesmo")
      pcall(CO.tn_depois)
      return false
    end
    local m = CO.menu("menu_coop_tn_ir")
    log("torneio: a luta voltou ao mapa; de volta ao menu do torneio" .. (m and "" or " (menu nao achado)"))
    if m then pcall(game.jump_to_menu, m) else pcall(CO.tn_depois) end
  end
  return true
end

function coop_tn_ir_pronto()
  local D = CO.dl
  game.reg0 = (D and D.tn and D.tn.pronto and not D.tn.entrou) and 1 or 0
end

-- a tropa do boneco com o nome, o rosto, o sexo e as habilidades de luta do outro jogador (O = a mensagem dele)
function CO.tn_boneco_tropa(O)
  local _, _, T = CO.tn_tropas()
  if not T then return end
  pcall(CO.dl_hab_aplicar, T, O.hab)
  if O.nome and O.nome ~= "" then pcall(game.troop_set_name, T, O.nome) end
  if O.sexo == 0 or O.sexo == 1 then pcall(game.troop_set_type, T, O.sexo) end
  if O.face and O.face:match("^[%xx]+$") then
    for alt = 0, 1 do
      if not pcall(game.troop_set_face_keys, T, O.face, alt) then
        game["s" .. (PF_REG_FACE + alt)] = O.face
        pcall(game.troop_set_face_keys, T, PF_REG_FACE + alt, alt)
      end
    end
  end
end

-- visitantes e armas da missao coop_torneio; reg0 = 1, reg1 = a cena da arena
function CO.tn_entrar()
  local D = CO.dl
  local T = D and D.tn
  if not (T and T.pronto and T.R) or T.entrou then return end
  local R = T.R
  local E1 = CO.tn_ler(1)
  local mt = CO.id("ID_mission_templates.py", "mst_coop_torneio") or (E1 and E1.mt)
  local _, J, BON = CO.tn_tropas()
  local eu, ele = R.eA, R.eB
  if not T.dono then eu, ele = R.eB, R.eA end
  if D.O then CO.tn_boneco_tropa(D.O) end
  local okH, hp = pcall(game.store_troop_health, 0, J, 0)
  D.vidaAntes = okH and co_num(hp) or nil
  pcall(game.modify_visitors_at_site, R.scn)
  pcall(game.reset_visitors)
  -- v120c: pelo script coop_tn_item (a operacao chamada direto do Lua nao valia: todos nasciam pelados)
  local si = CO.script("script_coop_tn_item")
  local nIt, nErr = 0, 0
  if mt and si then
    for e = 0, 31 do pcall(game.call_script, si, mt, e, -1) end
    for e, it in pairs(R.itens) do
      for _, i in ipairs(it) do
        if pcall(game.call_script, si, mt, e, i) then nIt = nIt + 1 else nErr = nErr + 1 end
      end
    end
  end
  CO.dl_log(string.format("torneio: armas: %d item(ns) nos pontos (missao %s, script %s, %d erro(s))", nIt,
    tostring(mt), tostring(si), nErr))
  local n = 0
  for e, tr in pairs(R.ent) do
    if e ~= eu and e ~= ele then pcall(game.set_visitor, e, tr); n = n + 1 end
  end
  pcall(game.set_visitor, eu, J)
  pcall(game.set_visitor, ele, BON)
  T.entrou = true
  D.t0 = getTime()
  game.reg0, game.reg1 = 1, R.scn
  CO.dl_log(string.format("torneio: entrando na arena (cena %d, fase %d): eu no ponto %d, %s no %d, %d lutador(es) NPC",
    R.scn, R.fase, eu, co_nomeJ(), ele, n))
end

function coop_tn_entrar()
  game.reg0 = 0
  local ok, err = pcall(CO.tn_entrar)
  if not ok then log("torneio: erro ao entrar na arena: " .. tostring(err)); game.reg0 = 0 end
end

-- de volta da luta: vida de antes, fim da mensagem
function CO.tn_depois()
  local D = CO.dl
  local T = CO.tn
  if D.vidaAntes then pcall(game.troop_set_health, game.const.trp_player, D.vidaAntes) end
  if D.did then CO.dlUltDid = D.did end
  -- v120k: quem saiu pelo Tab deixa a ultima mensagem (st 4 = sai) para o dono ver mesmo se ela chegar atrasada
  if not D.tnSaiu then escrever(CO.DL_OUT, "") end
  if T and not D.tn.dono and not D.tn.res then
    T.parceiro, T.fechado = false, true
    if D.tnSaiu then                                   -- v120k: sai pelo Tab: ja fui tirado da lista (eliminado)
      pcall(CO.tn_me_eliminar)
      log("torneio: sai da luta pelo Tab; fui eliminado")
    else
      log("torneio: a luta acabou sem o resultado de " .. co_nomeJ() .. "; sigo sozinho")
    end
  end
  CO.dl = nil
  log("torneio: de volta ao menu do torneio")
end

-- ---------- dentro da arena (missao coop_torneio) ----------
function coop_tn_antes()
  for i = 0, 3 do
    for j = 0, 3 do
      if i ~= j then pcall(game.team_set_relation, i, j, -1) end
    end
  end
end

-- v120e: o equipamento do torneio direto no agente (a lista do ponto pela missao nao vestia ninguem): tira as armas
-- que nao sao do torneio, veste a armadura/capacete e da as armas da lista (cavalo: pela missao ou nasce um, v120h)
function CO.tn_equipar(a, e)
  local D = CO.dl
  local T = D and D.tn
  local it = T and T.R and T.R.itens and T.R.itens[e]
  if not it or #it == 0 then return end
  local cav = CO.id("ID_items.py", "itm_practice_horse")
  local quer = {}
  for _, i in ipairs(it) do quer[i] = true end
  T.eqN, T.eqJa = T.eqN or 0, T.eqJa or 0
  for s = 0, 7 do
    local ok, v = pcall(game.agent_get_item_slot, 0, a, s)
    v = ok and co_num(v) or -1
    if v >= 0 and not quer[v] and (s <= 3 or s == 4 or s == 5) then pcall(game.agent_unequip_item, a, v) end
  end
  for _, i in ipairs(it) do
    if i ~= cav then
      local okH, tem = pcall(game.agent_has_item_equipped, a, i)
      if okH and tem == true then T.eqJa = T.eqJa + 1
      elseif pcall(game.agent_equip_item, a, i) then T.eqN = T.eqN + 1 end
    end
  end
  -- v120g (teste 20/12): arqueiros e besteiros ficavam parados e so lutavam corpo a corpo de perto: o arco/besta
  -- vestido depois de nascer vinha sem flechas contadas e a IA nao o escolhia. Enche a municao e poe a arma de tiro na
  -- mao dos NPC (o meu lutador escolhe sozinho, como no jogo normal)
  local arco, besta = CO.id("ID_items.py", "itm_practice_bow"), CO.id("ID_items.py", "itm_practice_crossbow")
  local tiro
  for _, i in ipairs(it) do if i == arco or i == besta then tiro = i end end
  if tiro then
    pcall(game.agent_refill_ammo, a)
    if a ~= D.eu then
      pcall(game.agent_set_wielded_item, a, tiro)
      pcall(game.agent_force_rethink, a)
    end
    T.eqTiro = (T.eqTiro or 0) + 1
  end
  -- v120h (teste 20/12): ninguem vinha a cavalo (Praven, cidades khergit etc. a pe). O menu agora escolhe a missao
  -- antes das armas, como o jogo base; se mesmo assim o cavalo da lista nao veio, nasce um cavalo de treino e monta
  if cav and quer[cav] then
    local okG, h = pcall(game.agent_get_horse, 0, a)
    h = okG and co_num(h) or -1
    if h >= 0 then
      T.cavJa = (T.cavJa or 0) + 1
    elseif pcall(game.agent_get_position, 0, a) then
      pcall(game.set_spawn_position, game.pos0)
      game.reg0 = -1
      pcall(game.spawn_horse, cav, 0)
      local nh = co_num(game.reg0) or -1
      if nh >= 0 then
        pcall(game.agent_set_horse, a, nh)
        local okM, m = pcall(game.agent_get_horse, 0, a)
        if okM and co_num(m) == nh then T.cavN = (T.cavN or 0) + 1 else T.cavErr = (T.cavErr or 0) + 1 end
      else
        T.cavErr = (T.cavErr or 0) + 1
      end
    end
  end
end

-- os agentes que nasceram nos pontos: o boneco do outro jogador; no dono os NPC (meus, de verdade); no outro PC os
-- bonecos dos NPC do dono, esperando a mensagem dizer qual agente de la e cada um (pelo ponto de entrada)
function CO.tn_agentes()
  local D = CO.dl
  local T = D.tn
  local _, _, BON = CO.tn_tropas()
  T.pend, T.pendCav, T.vistos = T.pend or {}, T.pendCav or {}, T.vistos or {}
  D.tnEntA = D.tnEntA or {}
  local n = 0
  if D.eu and not T.euEq then
    T.euEq = true
    local R = T.R or {}
    pcall(CO.tn_equipar, D.eu, T.dono and R.eA or R.eB)
  end
  pcall(function()
    for a in game.agentsIt() do
      if a ~= D.eu and not T.vistos[a] then
        local okH, h = pcall(game.agent_is_human, a)
        if okH and h == true then
          T.vistos[a] = true
          local okT, tr = pcall(game.agent_get_troop_id, 0, a)
          tr = okT and co_num(tr) or -1
          local okE, e = pcall(game.agent_get_entry_no, 0, a)
          e = okE and co_num(e) or -1
          pcall(CO.tn_equipar, a, e)
          local okC, c = pcall(game.agent_get_horse, 0, a)
          c = okC and co_num(c) or -1
          if tr == BON then
            D.bon = D.bon or a
            pcall(game.agent_ai_set_aggressiveness, a, 0)
            pcall(game.agent_set_no_death_knock_down_only, a, 1)
            if c >= 0 then D.bonCav[c] = true end
          elseif T.dono then
            D.npcMeus[a], D.tnEntA[a] = tr, e
          else
            pcall(game.agent_ai_set_aggressiveness, a, 0)
            T.pend[e] = a
            if c >= 0 then T.pendCav[e] = c; D.bonCav[c] = true end
          end
          n = n + 1
        end
      end
    end
  end)
  return n
end

function CO.tn_inicio()
  local D = CO.dl
  D.iniciou = true
  D.ondaT, D.cont = getTime(), 0
  local n = CO.tn_agentes()
  D.tn.scanT = getTime() + 1000
  local R = D.tn.R or {}
  CO.dl_log(string.format("torneio: na arena (fase %s): %d lutador(es) %s; boneco de %s: %s; equipamento: %d item(ns) " ..
    "ja vieram, %d vestido(s) agora, %d com arma de tiro (municao cheia); cavalos: %d vieram, %d montados agora, %d falha(s)",
    tostring(R.fase), n, D.tn.dono and "NPC meus" or "bonecos", co_nomeJ(), tostring(D.bon), D.tn.eqJa or 0,
    D.tn.eqN or 0, D.tn.eqTiro or 0, D.tn.cavJa or 0, D.tn.cavN or 0, D.tn.cavErr or 0))
end

-- (outro PC) o boneco do lutador S do dono: o agente que nasceu aqui no mesmo ponto
function CO.tn_adotar(S)
  local T = CO.dl.tn
  local a = S.ent and T.pend and T.pend[S.ent]
  if not a then return nil end
  T.pend[S.ent] = nil
  return { a = a, cav = (T.pendCav and T.pendCav[S.ent]) or -1 }
end

-- a cada quadro: resultado do dono (outro PC), a luta sai da mensagem, procura de novo os agentes, lutador que caiu
-- la antes de eu ver
function CO.tn_tick(agora)
  local D = CO.dl
  local T = D.tn
  local O = D.O
  if T.dono then
    if O and (O.st or 0) >= 1 and D.cena and D.cena:sub(1, 3) == "tn/" then D.cena = "tnx" end
  elseif not T.res and O and O.cena and O.cena:sub(1, 4) == "tnr/" then
    local R = CO.tn_res_ler(O.cena)
    if R then
      T.res = R
      CO.tn_lista_gravar(R.lista, true)
      CO.tn_definir(0, R.tier, R.bV)
      CO.dl_log(string.format("torneio: resultado de %s: eu %s, %s %s; %d participantes", co_nomeJ(),
        R.bDentro and "passei" or "fui eliminado", co_nomeJ(), R.aDentro and "passou" or "foi eliminado", #R.lista))
    end
  end
  if T.scanT and agora >= T.scanT then
    T.scanN = (T.scanN or 0) + 1
    T.scanT = (T.scanN < 3) and (agora + 1000) or nil
    CO.tn_agentes()
  end
  if not T.dono and T.pend and O and O.tr and (O.st or 0) >= 1 and agora - (T.limpoT or 0) > 1000 then
    T.limpoT = agora
    T.o1T = T.o1T or agora
    if agora - T.o1T > 3000 then
      local ents = {}
      for _, S in pairs(O.tr) do if S.ent then ents[S.ent] = true end end
      for e, a in pairs(T.pend) do
        if not ents[e] then T.pend[e] = nil; CO.bl_matar(a) end
      end
    end
  end
end

function CO.tn_res_ler(txt)
  local f, a, b, av, bv, L = tostring(txt or ""):match("^tnr/(%d+)/(%d)/(%d)/(%d)/(%d)/([%d%.]*)$")
  if not f then return nil end
  return { tier = tonumber(f), aDentro = (a == "1"), bDentro = (b == "1"), aV = tonumber(av), bV = tonumber(bv),
           lista = CO.tn_lista_de(L) }
end

-- v120h (pedido do usuario, regra do jogo base): jogador do time perdedor passa de fase pelos nocautes que fez
-- antes de cair: 1a fase 1, 2a e 3a fases 2, da 4a em diante nao passa (so se o time dele vencer)
function CO.tn_passa_ko(fase, k)
  fase, k = tonumber(fase) or 1, tonumber(k) or 0
  if fase <= 1 then return k >= 1 end
  if fase <= 3 then return k >= 2 end
  return false
end

-- (dono) quem passa de fase, como script_end_tournament_fight: o time vencedor (tv), nocautes e prioridade; jogador
-- de time perdedor passa pelos nocautes (CO.tn_passa_ko). O outro jogador vale como o jogador. Devolve "tnr/..."
function CO.tn_resultado(tv)
  local D = CO.dl
  local R = D.tn.R
  local _, J, B = CO.tn_tropas()
  local sn = CO.script("script_get_num_tournament_participants")
  local n = (sn and pcall(game.call_script, sn)) and (co_num(game.reg0) or 0) or 0
  local sr = CO.script("script_remove_tournament_participants_randomly")
  if sr and n >= 2 then pcall(game.call_script, sr, math.floor(n / 2)) end
  local sp = CO.script("script_get_troop_priority_point_for_tournament")
  local P, tA, tB = {}, nil, nil
  pcall(function()
    for a in game.agentsIt() do
      local okH, h = pcall(game.agent_is_human, a)
      if okH and h == true then
        local okT, tr = pcall(game.agent_get_troop_id, 0, a)
        tr = okT and co_num(tr) or -1
        local okM, tm = pcall(game.agent_get_team, 0, a)
        tm = okM and co_num(tm) or -1
        local okK, k = pcall(game.agent_get_kill_count, 0, a, 1)
        k = okK and co_num(k) or 0
        if tr >= 0 then
          local p = k * 160000
          if tv and tm == tv then p = p + 5000000 end
          if sp and pcall(game.call_script, sp, tr) then p = p + (co_num(game.reg0) or 0) end
          local jog = (a == D.eu) or (D.bon ~= nil and a == D.bon)
          if D.bon and a == D.bon then p, tB = p + 80000, tm end
          if a == D.eu then tA = tm end
          if jog and tm ~= tv and not CO.tn_passa_ko(R.fase, k) then p = 0 end
          -- v120k: quem desistiu (Tab) esta fora, mesmo com o time vencendo ou com nocautes
          if (a == D.eu and D.desistiu) or (D.bon and a == D.bon and D.bonSaiu) then p = 0 end
          P[#P + 1] = { tr = tr, p = p }
        end
      end
    end
  end)
  table.sort(P, function(x, y) return x.p > y.p end)
  local sa = CO.script("script_add_tournament_participant")
  for i = 1, math.floor((R.n or #P) / 2) do
    local x = P[i]
    if x and x.p > 0 and sa then pcall(game.call_script, sa, x.tr) end
  end
  local L = CO.tn_lista_ler()
  local aDentro, bDentro = false, false
  for _, tr in ipairs(L) do
    if tr == J then aDentro = true elseif tr == B then bDentro = true end
  end
  local E0 = CO.tn_ler(0)
  local fase = (E0 and E0.tier) or R.fase
  local aV, bV = (tv and tA == tv) and 1 or 0, (tv and tB == tv) and 1 or 0
  CO.tn_definir(0, fase, aV)
  CO.dl_log(string.format("torneio: fim da fase %d: time %s venceu; eu %s, %s %s; %d participantes", R.fase,
    tostring(tv), aDentro and "passei" or "fui eliminado", co_nomeJ(), bDentro and "passou" or "foi eliminado", #L))
  return string.format("tnr/%d/%d/%d/%d/%d/%s", fase, aDentro and 1 or 0, bDentro and 1 or 0, aV, bV,
    table.concat(L, "."))
end

function CO.tn_fim(agora, tv)
  local D = CO.dl
  local T = D.tn
  if D.sairT then return end
  if T.dono then
    local ok, r = pcall(CO.tn_resultado, tv)
    if ok and r then D.cena = r else CO.dl_log("torneio: erro no resultado: " .. tostring(r)) end
    D.sairT = agora + 4000                         -- como o jogo base: 4 s depois do fim
    if tv and D.eu and D.eu >= 0 then
      local okM, tm = pcall(game.agent_get_team, 0, D.eu)
      local sv = CO.script("script_play_victorious_sound")
      if okM and co_num(tm) == tv and sv then pcall(game.call_script, sv) end
    end
  else
    D.sairT = agora + (T.res and 3000 or 1000)
    CO.dl_log("torneio: fim da luta" .. (T.res and "" or " (sem o resultado de " .. co_nomeJ() .. ")"))
  end
  CO.dl_enviar(true)
end

-- fim da luta. Dono: um so time de pe, ou os dois jogadores caidos. Outro PC: o resultado do dono chegou
function CO.tn_regras(agora)
  local D = CO.dl
  local T = D.tn
  if not D.ko and D.eu and D.eu >= 0 then
    local ok, vivo = pcall(game.agent_is_alive, D.eu)
    if ok and vivo == false then D.ko = true end
  end
  if D.ko and D.st == 1 then D.st = 2 end
  local O = D.O
  local sil = agora - (D.ultT or D.entrouT or agora)
  if sil > 5000 then
    if agora - (D.connT or -1e9) >= 1000 then
      D.connT = agora
      local okC, c = pcall(CO.conexao_ok)
      if okC and c ~= nil then D.connOk = c end
    end
  else
    D.connOk = nil
  end
  if not T.dono then
    if T.res then return CO.tn_fim(agora) end
    if D.connOk == false or (O and O.st == 4) then return CO.tn_fim(agora) end
    return
  end
  if D.bon and not D.bonKo then
    local semOutro = not (O and (O.st or 0) >= 1) and agora - (D.entrouT or agora) > CO.TN_SEM_OUTRO
    if D.connOk == false or semOutro or (O and O.st == 4) then
      D.bonKo = true
      if O and O.st == 4 then
        -- v120k: ele saiu pelo Tab: o boneco some (nao cai), ele esta eliminado e a luta segue para mim
        D.bonSaiu = true
        if D.matar then D.matar[D.bon] = true end
        if not pcall(game.agent_fade_out, D.bon) then CO.bl_matar(D.bon) end
        if D.bonH and D.bonH >= 0 then pcall(game.agent_fade_out, D.bonH) end
        pcall(game.display_message, TR(co_nomeJ() .. " saiu da luta e foi eliminado do torneio.",
          co_nomeJ() .. " left the fight and was eliminated from the tournament.",
          co_nomeJ() .. " d\195\182v\195\188\197\159ten ayr\196\177ld\196\177 ve turnuvadan elendi."), 0xFFAA33)
        CO.dl_log("torneio: " .. co_nomeJ() .. " saiu da luta pelo Tab; o boneco dele some e a luta continua")
      else
        CO.bl_matar(D.bon)
        CO.dl_log("torneio: " .. co_nomeJ() .. " nao esta na luta (conexao ou saiu); o boneco dele cai")
      end
    end
  end
  if not (O and (O.st or 0) >= 1) and not D.bonKo and D.bon then return end   -- espera o outro entrar
  local vivos, nT, tv = {}, 0, nil
  pcall(function()
    for a in game.agentsIt() do
      local okH, h = pcall(game.agent_is_human, a)
      local okV, v = pcall(game.agent_is_alive, a)
      if okH and h == true and okV and v == true and not (a == D.bon and D.bonKo) and not (a == D.eu and D.ko) then
        local okT, t = pcall(game.agent_get_team, 0, a)
        t = okT and co_num(t)
        if t and not vivos[t] then vivos[t], nT, tv = true, nT + 1, t end
      end
    end
  end)
  if nT <= 1 or (D.ko and (D.bonKo or not D.bon)) then
    return CO.tn_fim(agora, (nT == 1) and tv or nil)
  end
end

-- Tab: reg0 = 2 pergunta "Give up the fight?"; 1 = sair (a luta ja acabou)
function coop_tn_tab()
  game.reg0 = 0
  local D = CO.dl
  if not D then game.reg0 = 1; return end
  local agora = getTime()
  if D.sairT then D.sairT = agora; return end
  if D.voltouT and agora - D.voltouT < 1500 then return end   -- Alt+Tab de volta a janela
  -- v120k (teste 20/12): quem entrou caido/desistido ficava preso na arena ate o fim da luta do outro (o Tab nao fazia
  -- nada). Quem entrou depois sai na hora (eliminado). O dono roda a luta (os NPC de verdade sao dele): sai no fim
  if D.ko then
    if not D.tn.dono then game.reg0 = 2; return end
    if agora - (D.tabAvisoT or -1e9) > 3000 then
      D.tabAvisoT = agora
      pcall(game.display_message, TR("Voce esta fora desta luta. A luta continua para " .. co_nomeJ() ..
        "; voce volta ao menu quando ela acabar.", "You are out of this fight. It goes on for " .. co_nomeJ() ..
        "; you will return to the menu when it ends.", "Bu d\195\182v\195\188\197\159ten \195\167\196\177kt\196\177n\196\177z. " ..
        co_nomeJ() .. " i\195\167in d\195\182v\195\188\197\159 s\195\188r\195\188yor; bitince men\195\188ye d\195\182neceksiniz."), 0xFFAA33)
    end
    return
  end
  game.reg0 = 2
end

-- v120k: tira o jogador J (eu, na lista daqui) da lista do torneio = eliminado (o menu do jogo base ve que sai)
function CO.tn_me_eliminar()
  local TP, J = CO.tn_tropas()
  for s = 0, 63 do
    local ok, tr = pcall(game.troop_get_slot, 0, TP, s)
    if ok and co_num(tr) == J then pcall(game.troop_set_slot, TP, s, -1) end
  end
end

-- desisti da luta (Tab, "Give up the fight?"). v120k (pedido do usuario): sem perder vida e eliminado do torneio, e a
-- luta continua para o outro jogador. Quem entrou depois: sai da arena na hora (o dono ve st 4: o boneco some e ele
-- segue). O dono: cai fora da luta (os NPC de verdade sao dele, a luta do outro depende do jogo dele) e volta no fim.
-- A vida de antes volta em CO.tn_depois (D.vidaAntes)
function coop_tn_desistir()
  local D = CO.dl
  if not D or not D.tn or D.sairT or not (D.eu and D.eu >= 0) then return end
  local agora = getTime()
  if not D.tn.dono then
    D.tnSaiu = true
    pcall(CO.tn_me_eliminar)
    D.st = 4
    D.sairT = agora
    CO.dl_log("torneio: sai da luta pelo Tab (eliminado; a luta continua para " .. co_nomeJ() .. ")")
    pcall(game.display_message, TR("Voce saiu da luta e foi eliminado do torneio.",
      "You left the fight and were eliminated from the tournament.",
      "D\195\182v\195\188\197\159ten ayr\196\177ld\196\177n\196\177z ve turnuvadan elendiniz."), 0xFFAA33)
    return
  end
  if D.ko then return end
  D.desistiu = true
  CO.dl_log("torneio: desisti da luta (eliminado; a luta continua para " .. co_nomeJ() .. ")")
  D.golpeAceito = { [D.eu] = true }
  pcall(game.agent_deliver_damage_to_agent, D.eu, D.eu, 1000)
  D.golpeAceito = nil
  D.ko = true
  pcall(game.display_message, TR("Voce desistiu e foi eliminado do torneio. A luta continua para " .. co_nomeJ() .. ".",
    "You gave up and were eliminated from the tournament. The fight goes on for " .. co_nomeJ() .. ".",
    "Vazge\195\167tiniz ve turnuvadan elendiniz. D\195\182v\195\188\197\159 " .. co_nomeJ() .. " i\195\167in s\195\188r\195\188yor."), 0xFFAA33)
end

-- v69: no mapa aberto (sem encontro nem menu): salva o mundo e so entao abre o menu que sai para a batalha
function CO.batalha_mapa(agora)
  local b = CO.batalha
  b.tm = b.tm or agora
  if agora - b.tm < 400 then return end
  if b.loc then return CO.dl_mapa(b, agora) end      -- v96: duelo na mesma janela
  if b.papel == "host" then
    autosave()
    log("batalha: mundo salvo no mapa antes de sair")
  else
    pcall(CO.pc2_salvar)                             -- estado do PC2 neste mundo
    if perfilEstado == "aplicado" and CO.e2 == "aplicado" then pcall(salvar_perfil) end
  end
  if b.copia then
    -- v95: o mundo NAO sai: o auxiliar abre a copia de batalha direto no servidor e este jogo fica parado no menu
    -- "Carregando batalha..." com a tela "batalha em andamento" por cima (o tempo do mapa nao anda em menus)
    local ip, via = "127.0.0.1", "este PC"
    if b.papel ~= "host" then ip, via = CO.ip_batalha() end
    local endereco = ip .. ":" .. CO.BAT_PORTA
    escrever("coop_copia.txt", "abrindo\r\n")
    -- o host espera o servidor subir (~3 s); o PC2 espera mais (o servidor do host abre primeiro)
    enviar_comando("batalha_copia|" .. endereco .. "|" .. ((b.papel == "host") and 3 or 8))
    log("batalha: pedi a copia de batalha em " .. endereco .. " (" .. via .. "); o mundo fica parado")
    b.fase, b.copiaT = "copia", agora
  else
    b.fase = "saindo"
  end
  local m = CO.menu("menu_coop_ir_batalha")
  if m then
    pcall(game.jump_to_menu, m)
  else
    log("batalha: nao achei o menu coop_ir_batalha")
  end
end

-- v62: enderecos de rede local (LAN) deste PC, vindos do auxiliar; vao no batimento para o outro PC
function CO.lan_texto()
  local l = ultimoStatus and ultimoStatus.lan
  if l and l ~= "" then return "|lan|" .. l end
  return ""
end

-- v62: o servidor recusa ("Incorrect authorization key") quem chega pelo Radmin com chave repetida/invalida, mas
-- aceita quem esta na mesma rede local. Se os dois PCs estao na mesma rede, usa o IP local do host.
function CO.ip_batalha()
  local meus = {}
  for ip in tostring((ultimoStatus and ultimoStatus.lan) or ""):gmatch("[%d%.]+") do
    local pre = ip:match("^(%d+%.%d+%.%d+)%.")
    if pre then meus[pre] = true end
  end
  for ip in tostring(CO.outroLan or ""):gmatch("[%d%.]+") do
    local pre = ip:match("^(%d+%.%d+%.%d+)%.")
    if pre and meus[pre] then return ip, "rede local" end
  end
  return tostring(cfg.ip), "Radmin/internet"
end

-- chamada pela missao coop_pvp ao comecar (no jogo de cada um)
function coop_pvp_comecou()
  if CO.batalha then CO.batalha.entrou = true end
  escrever("coop_cobrir.txt", "0\r\n")             -- v67: a tela preta da missao assume (o auxiliar sai em 1,5 s)
  log("batalha: entrei na batalha entre jogadores")
end

-- v68: a batalha acabou (no jogo de cada um, logo antes de sair da missao). O jogo cai na tela do multiplayer;
-- o auxiliar cobre a tela e clica em "Anterior" para chegar ao menu principal (que abre o lobby sozinho)
function coop_pvp_saindo()
  -- v73: "|a" = ainda na tela do multiplayer (o auxiliar clica em Anterior); a tela preta fica ate o mundo abrir
  escrever("coop_cobrir.txt", "1|" .. TR("Retornando ao mundo...", "Returning to the world...", "D\195\188nyaya d\195\182n\195\188l\195\188yor...") .. "|a\r\n")
  enviar_comando("voltar_menu")
end

-- v88 (host, no lobby, chamada pelo coop_tick): voltando da batalha, o "Carregar Jogo" do host so aparece com o PC2
-- conectado. Se o PC2 caiu e nao reconecta em 45 s, a tela preta sai e o jogador do PC1 pode usar o menu ou fechar o
-- jogo. Se o PC2 conectar depois, a tela volta e o mundo carrega sozinho como sempre.
-- v88b: 25 s; depois de 5 s, aviso no canto inferior esquerdo da tela preta com a contagem dos 20 s que faltam
CO.RET_SEM_PC2, CO.RET_AVISO = 25000, 5000
function coop_retorno_tick(peer)
  local a = CO.autoCarregar
  if not (CO.retornando and a and a.papel == "host") then CO.retSemPc2, CO.retNota = nil, nil; return end
  local agora = getTime()
  if tonumber(peer) == 1 then
    CO.retSemPc2 = nil
    if CO.retNota and not a.desistiu then             -- conectou durante o aviso: tira o aviso
      CO.retNota = nil
      escrever("coop_cobrir.txt", "1|" .. TR("Retornando ao mundo...", "Returning to the world...", "D\195\188nyaya d\195\182n\195\188l\195\188yor...") .. "\r\n")
      log("batalha: o outro jogador conectou; aviso tirado")
    end
    if a.desistiu then
      CO.retNota = nil
      a.desistiu, a.n, a.pedidoT = nil, 0, nil
      CO.retornando = agora
      escrever("coop_cobrir.txt", "1|" .. TR("Retornando ao mundo...", "Returning to the world...", "D\195\188nyaya d\195\182n\195\188l\195\188yor...") .. "\r\n")
      log("batalha: o outro jogador conectou de novo; voltando ao mundo")
    end
    return
  end
  if a.desistiu then return end
  CO.retSemPc2 = CO.retSemPc2 or agora
  local passou = agora - CO.retSemPc2
  if passou >= CO.RET_AVISO and passou < CO.RET_SEM_PC2 then
    local falta = math.max(1, math.ceil((CO.RET_SEM_PC2 - passou) / 1000))
    local nota = TR("O outro jogador ainda nao conectou. Se ele nao conectar em " .. falta .. " s, voce volta para o lobby.", "The other player has not connected yet. If they do not connect within " .. falta .. " s, you will go back to the lobby.",
      "Di\196\159er oyuncu hen\195\188z ba\196\159lanmad\196\177. " .. falta .. " sn i\195\167inde ba\196\159lanmazsa lobiye d\195\182nersiniz.")
    if nota ~= CO.retNota then
      if not CO.retNota then log("batalha: o outro jogador nao conectou em 5 s; aviso na tela preta") end
      CO.retNota = nota
      escrever("coop_cobrir.txt", "1|" .. TR("Retornando ao mundo...", "Returning to the world...", "D\195\188nyaya d\195\182n\195\188l\195\188yor...") .. "|n:" .. nota .. "\r\n")
    end
  end
  if passou >= CO.RET_SEM_PC2 then
    a.desistiu, CO.retNota = true, nil
    escrever("coop_cobrir.txt", "0\r\n")
    pcall(game.display_message, TR("O outro jogador nao voltou da batalha. Voce pode usar o menu, fechar o jogo ou esperar ele conectar.", "The other player did not come back from the battle. You can use the menu, close the game or wait for them to connect.",
      "Di\196\159er oyuncu sava\197\159tan d\195\182nmedi. Men\195\188y\195\188 kullanabilir, oyunu kapatabilir veya ba\196\159lanmas\196\177n\196\177 bekleyebilirsiniz."), 0xFFAA33)
    log("batalha: o outro jogador nao conectou em " .. math.floor(CO.RET_SEM_PC2 / 1000) .. " s; tirei a tela preta")
  end
end

-- chamada a cada quadro no menu principal: conecta no servidor da batalha (com novas tentativas)
function coop_menu_tick()
  -- v73: voltando ao mundo ha mais de 2,5 min e nada: tira a tela preta (o jogador nao fica preso)
  if CO.retornando and getTime() - CO.retornando > 150000 then
    CO.retornando, CO.autoCarregar = nil, nil
    escrever("coop_cobrir.txt", "0\r\n")
    log("batalha: o mundo nao abriu em 2,5 min; tirei a tela preta")
  end
  if CO.perfil_mp_tick then pcall(CO.perfil_mp_tick) end   -- v90: sem perfil de multiplayer -> tela de perfis
  local b = CO.batalha
  if not b or b.entrou then return end
  local agora = getTime()
  if b.fase == "menu" then
    -- v64: o servidor ja abriu quando os dois aceitaram; o PC1 entra primeiro e o PC2 logo depois
    local espera = (b.papel == "host") and 2500 or 7000
    if agora - b.t0 < espera then return end
    -- v61: uma tentativa so. Antes ele tentava de novo a cada volta ao menu, e o botao "Voltar" das telas do
    -- multiplayer caia de novo na lista de servidores.
    b.tent = b.tent + 1
    local ip, via = "127.0.0.1", "este PC"
    if b.papel ~= "host" then ip, via = CO.ip_batalha() end
    local endereco = ip .. ":" .. CO.BAT_PORTA
    local ok, err = pcall(game.multiplayer_connect_to_server, endereco, CO.BAT_SENHA)
    log("batalha: conectando em " .. endereco .. " (" .. via .. ")" .. (ok and "" or (" (erro: " .. tostring(err) .. ")")))
    b.fase, b.tc = "conectando", agora
  end
end

-- v66: voltando da batalha entre jogadores, o menu principal abre sozinho a tela certa (uma vez):
-- reg0 = 1 -> lobby do host; reg0 = 2 -> formulario Conecte-se (ja conectando; vira o lobby do cliente); 0 = nada
function coop_volta_lobby()
  local v = CO.voltaLobby
  game.reg0 = 0
  if not v then return end
  CO.voltaLobby = nil
  game.reg0 = (v == "host") and 1 or 2
  CO.autoCarregar = { papel = (v == "host") and "host" or "cliente", t = getTime() }
  log("batalha: abrindo o " .. ((v == "host") and "lobby do host" or "lobby do cliente") .. " para carregar o mundo")
end

-- v66: o botao nativo "Carregar Jogo" apareceu no lobby. Se viemos da batalha (ate 10 min), o auxiliar clica nele,
-- no slot certo e em Carregar (uma vez)
function coop_carregar_visivel()
  local a = CO.autoCarregar
  if not a then return end
  -- v73: LIGADO de novo (o clique errado era a janela mudando de tamanho no meio: o auxiliar tirava o jogo do modo
  -- maximizado). PC1: o save sg00..sg07 da batalha; PC2: o sg08. Ate 3 tentativas, 20 s entre elas; se nao der,
  -- a tela preta sai e o jogador carrega a mao.
  local agora = getTime()
  if agora - a.t > 600000 then CO.autoCarregar = nil; return end
  if a.pedidoT and agora - a.pedidoT < 40000 then return end     -- v77: o auxiliar tenta por ~32 s
  if (a.n or 0) >= 3 then
    CO.autoCarregar, CO.retornando = nil, nil
    escrever("coop_cobrir.txt", "0\r\n")
    pcall(game.display_message, TR("Nao consegui carregar o mundo sozinho: clique em Carregar Jogo.", "Could not load the world automatically: click Load Game.",
      "D\195\188nya otomatik olarak y\195\188klenemedi: Oyun Y\195\188kle'ye t\196\177klay\196\177n."), 0xFFAA33)
    log("batalha: 3 tentativas de carregar o mundo sozinho falharam; o jogador carrega a mao")
    return
  end
  a.n, a.pedidoT = (a.n or 0) + 1, agora
  enviar_comando("auto_carregar|" .. a.papel)
  log("batalha: pedi ao auxiliar para carregar o mundo (" .. a.papel .. ", tentativa " .. a.n .. ")")
end

-- v64: reg0 = 1 enquanto o menu principal so esta de passagem para a batalha (tela "Carregando batalha...")
function coop_batalha_ativa()
  local b = CO.batalha
  game.reg0 = (b and not b.entrou and (b.fase == "menu" or b.fase == "conectando")) and 1 or 0
end

-- v90: PERFIL DE MULTIPLAYER. A batalha entre jogadores usa o multiplayer do jogo, que exige um perfil. Sem perfil,
-- no menu principal o auxiliar abre a tela de perfis (botao Multiplayer invisivel) e mostra o aviso "crie um perfil";
-- quando o perfil e criado o aviso pede para voltar ao menu; de volta ao menu com perfil, o aviso some.
CO.perfilMp = { pedidos = 0, t = -1e9, chk = -1e9, pendente = false }
function CO.perfis_mp()
  local ok, n = pcall(game.multiplayer_get_num_profiles, 0)
  if ok and tonumber(n) then return tonumber(n) end
  local ap = os.getenv and os.getenv("APPDATA")                -- reserva: o arquivo de perfis do WSE2
  if not ap then return nil end
  local f = io.open(ap .. "\\Mount&Blade Warband WSE2\\profiles.dat", "rb")
  if not f then return 0 end
  local b = f:read(12) or ""
  f:close()
  if #b < 12 then return 0 end
  local b1, b2, b3, b4 = b:byte(9, 12)
  return b1 + b2 * 256 + b3 * 65536 + b4 * 16777216
end

function CO.perfil_mp_tick()
  if CO.batalha or CO.retornando or CO.autoCarregar then return end
  local P, agora = CO.perfilMp, getTime()
  if agora - P.chk < 1000 then return end
  P.chk = agora
  -- v112: desde a v106 toda batalha entre jogadores e na mesma janela (sem servidor, sem perfil de multiplayer).
  -- So pede o perfil se alguem voltou uma batalha para o servidor (coop_duelo/batalha_servidor.txt).
  if CO.dl_ativo() and CO.bl_ativo() then
    if P.pendente then P.pendente = false; enviar_comando("perfil_mp|ok") end
    return
  end
  local n = CO.perfis_mp()
  if n == nil then return end
  if n == 0 then
    if P.pedidos < 2 and agora - P.t > 15000 then
      P.pedidos, P.t, P.pendente = P.pedidos + 1, agora, true
      enviar_comando("perfil_mp|criar")
      log("perfil de multiplayer: nenhum; pedi ao auxiliar para abrir a tela de perfis")
    end
  elseif P.pendente then
    P.pendente = false
    enviar_comando("perfil_mp|ok")
    log("perfil de multiplayer: criado (" .. n .. ")")
  end
end

function coop_menu_principal()
  CO.conjTrava = nil                                 -- v130
  -- v60: ida e volta da batalha entre jogadores
  if CO.batalha then
    if CO.batalha.entrou then
      log("batalha: voltei da batalha entre jogadores")
      -- v62: volta ao mundo: o host fecha o servidor e continua hospedando; o PC2 reconecta sozinho
      if CO.batalha.papel == "host" then
        enviar_comando("batalha_parar")
        if not (ultimoStatus and ultimoStatus.role == "host") then enviar_comando("host|" .. numero_porta()) end
      else
        enviar_comando("join|" .. cfg.ip .. "|" .. numero_porta())
      end
      CO.voltaLobby = CO.batalha.papel                -- v66: o menu abre sozinho o lobby (botao Carregar Jogo)
      escrever("coop_out.txt", "")                    -- v68: a resposta da batalha nao pode ser reenviada depois
      -- v73: chegou ao menu: para os cliques em Anterior, mas a tela preta continua ate o mundo abrir (o auxiliar
      -- carrega o mundo sozinho e segura os cliques dos jogadores)
      escrever("coop_cobrir.txt", "1|" .. TR("Retornando ao mundo...", "Returning to the world...", "D\195\188nyaya d\195\182n\195\188l\195\188yor...") .. "\r\n")
      CO.retornando = getTime()
      CO.batalha = nil
    elseif CO.batalha.fase == "saindo" then
      CO.batalha.fase, CO.batalha.t0 = "menu", getTime()
      log("batalha: no menu principal; vou conectar no servidor da batalha")
    elseif CO.batalha.fase == "conectando" and getTime() - (CO.batalha.tc or 0) > 3000 then
      -- v61: voltou ao menu sem ter entrado na batalha (desistiu/falhou): encerra, sem tentar de novo
      log("batalha: voltei ao menu sem entrar na batalha; encerrada")
      escrever("coop_cobrir.txt", "0\r\n")
      if CO.batalha.papel == "host" then enviar_comando("batalha_parar") end
      CO.batalha = nil
    end
  end
  local estavaNoMundo = (ultimaData ~= nil)
  local papel = ultimoStatus and ultimoStatus.role
  -- v67: indo para a batalha entre jogadores, o host NAO manda "fim": isso apagava a resposta "ataque_r lutar" que
  -- ainda estava em coop_out.txt (o auxiliar estava ocupado abrindo o servidor) e o PC2 nunca ia para a batalha
  if estavaNoMundo and papel == "host" and not CO.batalha then
    escrever("coop_out.txt", "fim|" .. tostring(getTime()))
    log("o host saiu do mundo: avisando o PC2 para voltar ao menu principal")
  end
  -- v130: o auxiliar reenvia a ultima mensagem ao reconectar: a do mundo que acabou nao pode ir
  if papel ~= "host" and not CO.batalha then escrever("coop_out.txt", "") end
  if estiveNoMundo then
    -- PC2: saiu do mundo do host -> desconecta e apaga o mundo recebido (antes so acontecia ao abrir o menu COOP)
    estiveNoMundo = false
    hostNoMapa = false
    local vivo = ultimoStatus and auxiliar_vivo(ultimoStatus)
    if vivo then
      log("o PC2 saiu do mundo: pedindo ao auxiliar para desconectar e apagar o mundo recebido")
      enviar_comando("purge")
    end
  end
  if estavaNoMundo then
    -- o proximo mundo comeca do zero (mesmo que seja o mesmo save, com a mesma data)
    ghost = nil; alvo, atual = nil, nil; limpezaFeita = false; proximoAutoSave = nil
    perfil_reiniciar(); mundoAvisado = false
    relLimpo, repLimpo = false, false
    CO.noMenuPrincipal = true
    rel_reiniciar(); replica_reiniciar()
    CO.noMenuPrincipal = false
    ultimaData = nil
    -- v72: o resultado da batalha entre jogadores e lido de novo no proximo mundo. Antes isto so recomecava quando
    -- a data do jogo voltava; o save feito antes da batalha tem a mesma data, entao o resultado nunca era aplicado.
    CO.pvpIni, CO.pvpHostFeito, CO.preso, CO.pvpPend, CO.pvpEnviar, CO.pvpEnvT = false, false, nil, nil, nil, nil
  end
  CO.saindo, CO.viuHost, CO.semConexaoT, CO.papel = false, false, nil, nil
  CO.auxVi, CO.auxT = nil, nil
  CO.peerData, CO.peerDataT, CO.acelT, CO.conectado = nil, nil, nil, false
  CO.e2, CO.e2Erro, CO.vpos, CO.velSlot = "esperando", false, {}, nil
  CO.e2Arq, CO.perfilExtraUlt, CO.idFeito = nil, nil, false
  CO.salvarEntradaT, CO.voltouBatalha = nil, nil      -- v94
  CO.reinos_reiniciar()
  CO.meuEstado, CO.ultHB, CO.outro, CO.outroTxt, CO.congelados = nil, nil, nil, nil, {}
  CO.carrega = nil                                     -- v88
  -- v69: o ultimo evento que ja chegou (ex.: "ataque" da batalha que acabou de acontecer) continua marcado como
  -- tratado. Antes ele era esquecido aqui e, ao carregar o mundo, a tela "Estamos sendo atacados" abria de novo.
  local evVisto = tostring(ler("coop_in.txt") or ""):match("|ev|(%d+)|") or CO.evUlt
  CO.ev, CO.evUlt, CO.espera, CO.outroCap, CO.pc2Pol = nil, nil, nil, nil, nil
  CO.atacado = nil                                     -- v81
  CO.saque, CO.convitePend = nil, nil                  -- v115
  CO.conj, CO.conjSair = nil, nil                      -- v83
  CO.evUlt = evVisto
  CO.fimIgnorar = ler("coop_in.txt")
  CO.inVelho, CO.midAvisado = CO.fimIgnorar, nil       -- v94: o que estava la e da sessao que acabou
end
CO.inVelho = ler("coop_in.txt")                        -- v94: sobra de quando o jogo foi aberto pela ultima vez

-- =====================================================================================================
-- v117: OS DOIS JOGADORES NA MESMA CIDADE / CASTELO / VILA (fase 1: se ver, sem luta)
-- Cada PC continua com a SUA cidade (moradores, guardas e mercadores do proprio jogo). So o outro JOGADOR aparece,
-- como um boneco (tropa coop_pvp_jogador, com o rosto, o nome e o equipamento dele, como no duelo), quando os dois
-- estao na MESMA cena (store_current_scene: a rua de Praven e a taverna de Praven sao cenas diferentes).
-- Missoes: town_default, town_center, village_center, visit_town_castle, castle_visit (coop_cd_gatilhos no
-- module_mission_templates). Canal: o do duelo (coop_dl_out.txt -> auxiliar -> coop_dl_in.txt do outro), com
-- mensagens que comecam com "C":
--   C;st;cena;x;y;z;giro;golpe;dir;defesa;arma0;arma1;equip;nome;rosto;sexo;seq:hora;#
--   st 1 = estou nesta cena, 0 = sai. Cenas diferentes: 1 mensagem por segundo (so o aviso de onde estou); na
--   mesma cena: a cada 50 ms. Sem mensagem nova por 4 s = o boneco sai.
-- O boneco anda e age com as funcoes do boneco do duelo (CO.dl_seguir/dl_acao/dl_conter), com CO.cd no lugar de
-- CO.dl durante a chamada (CO.cd_com). Fase 1: golpe entre os dois (e no boneco) nao tira vida (coop_cd_golpe).
-- =====================================================================================================
-- v117b (teste local): CD_VALIDO 4 s -> 60 s (a janela do jogo sem foco pausa e o boneco sumia/voltava; a saida de
-- verdade chega na hora com st=0). O equipamento e o do AGENTE (CO.cd_eq_agente: 8 espacos + o cavalo em que esta
-- montado), nao o do inventario: no salao do lorde ele nasce sem armas e na rua a cavalo, como o outro esta.
CO.CD_ENVIO, CO.CD_AVISO, CO.CD_VALIDO, CO.CD_EQ = 50, 1000, 60000, 1000
-- v118 (FASE 2: luta): os dois jogadores em GUERRA (coop_pode_doar = 0: reinos diferentes em guerra) e o feudo e do
-- reino de um deles -> um pode bater no outro. Cada PC manda a marca "g" (eu acho que estamos em guerra aqui); so vale
-- com as DUAS marcas (versao antiga nao manda = sem luta). Golpe: quem BATE decide (como no duelo, v116): o meu golpe
-- no boneco dele vale aqui na hora (sem derrubar) e vai na mensagem (campo 19, por 2 s); o PC dele aplica no jogador
-- de verdade, a nao ser que ele estivesse defendendo. Vida dele (campo 18, %) acerta a do boneco. Quem chegaria a 0 e
-- NOCAUTEADO: marca "k", o boneco dele cai no outro PC e, 2 s depois, ele e expulso para o mapa.
CO.CD_GUERRA_T, CO.CD_GOLPE_VALE, CO.CD_KO_SAIR = 5000, 2000, 2000

-- estamos em guerra NESTE feudo? (o feudo vem do meu estado: "cidade:X" / "cerco:X")
function CO.cd_guerra()
  local centro = tonumber(tostring(CO.meuEstado or ""):match("^cidade:(%d+)") or
                          tostring(CO.meuEstado or ""):match("^cerco:(%d+)$") or "")
  if not CO.conectado then return false, centro, "sem conexao" end
  if not centro then return false, nil, "feudo desconhecido (estado " .. tostring(CO.meuEstado) .. ")" end
  local c = game.const
  local pol = CO.politica_ler()
  local meu = (pol and co_num(pol[1]) and pol[1] > 0) and pol[1] or c.fac_player_faction
  local nomeDele, dele = CO.reino_do_outro()
  local function nf(f) if not co_num(f) then return tostring(f) end pcall(game.str_store_faction_name, 5, f); return tostring(game.s5) .. "/" .. f end
  local reinos = "meu reino " .. nf(meu) .. ", o dele " .. nf(dele)
  if CO.jogadores_em_paz() then return false, centro, "os dois reinos nao estao em guerra (" .. reinos .. ")" end
  local okF, fc = pcall(game.store_faction_of_party, 0, centro)
  fc = okF and co_num(fc) or -99
  local dono = fc == meu or fc == c.fac_player_supporters_faction or (dele and fc == dele) or
               (c.fac_coop_outro_reino and fc == c.fac_coop_outro_reino)
  if not dono then return false, centro, "o feudo e de " .. nf(fc) .. ", de nenhum dos dois (" .. reinos .. ")" end
  return true, centro, "em guerra; feudo de " .. nf(fc) .. " (" .. reinos .. ")"
end

-- equipamento do agente a: "i0,i1,...,i7,cavalo" (-1 = vazio); nil se nao der para ler
function CO.cd_eq_agente(a)
  if not a or a < 0 then return nil end
  local t = {}
  for i = 0, 7 do
    local ok, it = pcall(game.agent_get_item_slot, 0, a, i)
    if not ok then return nil end
    t[#t + 1] = tostring(co_num(it) or -1)
  end
  local cav = -1
  local okH, h = pcall(game.agent_get_horse, 0, a)
  h = okH and co_num(h) or -1
  if h >= 0 then
    local okI, it = pcall(game.agent_get_item_id, 0, h)
    cav = okI and co_num(it) or -1
  end
  t[#t + 1] = tostring(cav)
  return table.concat(t, ",")
end

-- milissegundos desde o comeco desta missao (zera a cada missao nova); nil se nao der
function CO.cd_missao_ms()
  local ok, v = pcall(game.store_mission_timer_a_msec, 0)
  return ok and co_num(v) or nil
end

-- chama f com CO.dl = C (as funcoes do boneco do duelo leem o estado de CO.dl)
function CO.cd_com(C, f, ...)
  local antes = CO.dl
  CO.dl = C
  local ok, r = pcall(f, ...)
  CO.dl = antes
  if not ok and not C.erroVisto then
    C.erroVisto = true
    log("cidade: erro no boneco: " .. tostring(r))
  end
  return r
end

-- v119d: emb = 1 na emboscada da cidade/vila a noite (bandits_at_night): o outro jogador na mesma cena aparece
-- durante a luta com os bandidos, mas sem luta entre os dois
function coop_cd_comecou(emb)
  -- (sem herdar da cena anterior: o tick da missao nova chama sem nada antes do ti_after_mission_start dela)
  local emboscada = (co_num(emb) == 1)
  CO.cd = nil
  local okS, cena = pcall(game.store_current_scene, 0)
  cena = okS and co_num(cena) or -1
  if cena < 0 then return end
  local P = game.const.trp_player
  pcall(game.str_store_troop_name, 5, P)
  local okF, face = pcall(face_ler, 0)
  local okX, sexo = pcall(game.troop_get_type, 0, P)
  CO.cd = { cena = cena, t0 = getTime(), seq = 0, eq = CO.meu_eq(), nome = CO.dl_limpo(game.s5),
            face = (okF and face and face:match("^[%xx]+$")) and face or "", sexo = (okX and co_num(sexo)) or 0,
            inBruto = ler(CO.DL_IN) }                    -- o que ja estava no arquivo e de antes: nao vale
  CO.cd.mt = CO.cd_missao_ms()
  CO.cd.emboscada = emboscada and true or nil
  local okG, g, centro, motivo = pcall(CO.cd_guerra)
  if CO.cd.emboscada then g, motivo = false, "emboscada de bandidos (os dois so se veem)" end
  CO.cd.guerra, CO.cd.centro, CO.cd.guerraT = okG and g or false, okG and centro or nil, getTime()
  log("cidade: entrei na cena " .. cena .. " (o outro jogador aparece se estiver na mesma cena); luta " ..
      (CO.cd.guerra and "LIBERADA" or "bloqueada") .. ": " .. tostring(okG and motivo or ("erro: " .. tostring(g))))
  CO.cd_com(CO.cd, CO.dl_eu_ler)                         -- a 1a mensagem ja leva a minha posicao
  CO.cd.eq = CO.cd_eq_agente(CO.cd.eu) or CO.cd.eq
  CO.cd_enviar(CO.cd, getTime())
end

-- a cada quadro da missao (cidade/castelo/vila)
function coop_cd_tick()
  local C = CO.cd
  if not C then return end
  -- v117b: o tick da missao NOVA roda antes do ti_after_mission_start: CO.cd ainda era o da cena anterior, com os
  -- agentes de la ("SCRIPT ERROR: Invalid Agent ID: 15" no teste). Missao nova (o cronometro voltou) = comeca de novo
  local mt = CO.cd_missao_ms()
  if mt and C.mt and mt < C.mt then
    coop_cd_comecou()
    return
  end
  C.mt = mt or C.mt
  local agora = getTime()
  if agora - (C.guerraT or -1e9) >= CO.CD_GUERRA_T then         -- v118: guerra/paz pode mudar com a cena aberta
    C.guerraT = agora
    local okG, g, _, motivo = pcall(CO.cd_guerra)
    g = okG and g or false
    if C.emboscada then g = false end                            -- v119d
    if g ~= C.guerra then log("cidade: luta " .. (g and "LIBERADA" or "bloqueada") .. " agora: " .. tostring(okG and motivo or "erro")) end
    C.guerra = g
  end
  if C.ko and not C.expulso and agora - C.ko >= CO.CD_KO_SAIR then
    C.expulso = true
    CO.cd_expulsar(C)
  end
  CO.cd_com(C, CO.dl_eu_ler)
  if agora - (C.eqT or -1e9) >= CO.CD_EQ then
    C.eqT = agora
    C.eq = CO.cd_eq_agente(C.eu) or C.eq
  end
  CO.cd_receber(C, agora)
  local O = C.O
  local junto = O and O.st == 1 and O.cena == C.cena and agora - O.t < CO.CD_VALIDO
  if junto and C.bon and O.eq and O.eq ~= "" and C.bEq and O.eq ~= C.bEq then
    CO.cd_tirar_boneco(C, "o equipamento/cavalo dele mudou")   -- nasce de novo ja com o novo
  end
  if junto and O.ko and C.bon and not C.bonKo then CO.cd_boneco_cair(C) end
  if junto then
    if not C.bon and not O.ko and O.x and O.y and agora >= (C.criarT or 0) then
      CO.cd_criar_boneco(C, O)
      if not C.bon then C.criarT = agora + 3000 end      -- nao nasceu: tenta de novo em 3 s
    end
    if C.bon then CO.cd_boneco(C, O) end
  elseif C.bon then
    CO.cd_tirar_boneco(C, (O and O.st == 0) and "o outro jogador saiu da cena" or
      ((O and O.cena ~= C.cena) and "o outro jogador foi para outra cena" or "sem noticias do outro jogador"))
  end
  CO.cd_times(C)                                         -- v118b: inimigos de verdade so durante a luta
  if agora - (C.dupT or -1e9) >= 1000 then C.dupT = agora; pcall(CO.cd_tirar_duplicado, C) end
  if agora - (C.envT or -1e9) >= (junto and CO.CD_ENVIO or CO.CD_AVISO) then CO.cd_enviar(C, agora) end
end

-- v119: o fantasma do outro jogador fica anexado a cidade como um lorde; a sala do lorde poe na cena todo lorde
-- presente, e aparecia um segundo "pc2" (com Falar) parado ao lado do trono. O boneco de verdade e a tropa
-- trp_coop_pvp_jogador: qualquer agente da tropa trp_coop_outro_jogador na cena sai (some, sem morrer).
function CO.cd_tirar_duplicado(C)
  local Q = game.const.trp_coop_outro_jogador
  if not Q then return end
  for a in game.agentsIt() do
    local okT, tr = pcall(game.agent_get_troop_id, 0, a)
    if okT and co_num(tr) == Q and a ~= C.bon and a ~= C.eu then
      local okV, vivo = pcall(game.agent_is_alive, a)
      if okV and vivo == true then
        if not pcall(game.agent_fade_out, a) then pcall(game.remove_agent, a) end
        C.dupLog = (C.dupLog or 0) + 1
        if C.dupLog <= 3 then log("cidade: tirei o " .. co_nomeJ() .. " duplicado (o jogo o pos na cena como lorde da cidade; agente " .. a .. ")") end
      end
    end
  end
end

function CO.cd_enviar(C, agora)
  C.envT = agora
  local function n(v, casas)
    if v == nil then return "" end
    return string.format("%." .. (casas or 0) .. "f", v)
  end
  C.seq = ((C.seq or 0) + 1) % 100000
  -- v118: + marcas (g = guerra aqui, k = nocauteado), vida (%) e os meus golpes no boneco dele dos ultimos 2 s
  local G = {}
  if C.golpesOut then
    local fica = {}
    for _, g in ipairs(C.golpesOut) do
      if agora - g.t <= CO.CD_GOLPE_VALE then fica[#fica + 1] = g; G[#G + 1] = g.txt end
    end
    C.golpesOut = fica
  end
  local L = { "C", C.sair and 0 or 1, C.cena, n(C.x, 2), n(C.y, 2), n(C.z, 2), n(C.giro, 1), n(C.golpe), n(C.dir),
              n(C.def), n(C.w0), n(C.w1), C.eq or "", C.nome or "", C.face or "", C.sexo or 0,
              C.seq .. ":" .. math.floor(agora), (C.guerra and "g" or "") .. (C.ko and "k" or ""), n(C.vida),
              table.concat(G, ","), "#" }
  escrever(CO.DL_OUT, table.concat(L, ";") .. "\r\n")
end

-- mensagem "C" nova do outro PC -> C.O (o resto do arquivo, de duelo/batalha, e ignorado aqui)
function CO.cd_receber(C, agora)
  local bruto = ler(CO.DL_IN)
  if not bruto or bruto == C.inBruto then return end
  C.inBruto = bruto
  local corpo = bruto:match("^%d+|C;(.-);#")
  if not corpo then return end
  local f = {}
  for v in (corpo .. ";"):gmatch("([^;]*);") do f[#f + 1] = v end
  local A = C.O
  local O = { st = tonumber(f[1]) or 0, cena = tonumber(f[2]), x = tonumber(f[3]), y = tonumber(f[4]),
              z = tonumber(f[5]), giro = tonumber(f[6]), golpe = tonumber(f[7]), dir = tonumber(f[8]),
              def = tonumber(f[9]), w0 = tonumber(f[10]), w1 = tonumber(f[11]), eq = f[12], nome = f[13],
              face = f[14], sexo = tonumber(f[15]), t = agora, vx = 0, vy = 0 }
  O.ddir = O.dir
  -- v118: marcas, vida e golpes (versao antiga: campos vazios = sem guerra)
  local marcas = f[17] or ""
  O.guerra, O.ko, O.vida = marcas:find("g", 1, true) ~= nil, marcas:find("k", 1, true) ~= nil, tonumber(f[18] or "")
  if A and A.ko ~= O.ko and O.ko then log("cidade: " .. tostring(O.nome) .. " foi nocauteado") end
  if f[19] and f[19] ~= "" then CO.cd_golpes_aplicar(C, O, f[19], agora) end
  -- relogio de quem mandou -> o meu (como no duelo): o menor (chegada - hora dele) da janela de 3 s
  O.ts = tonumber(tostring(f[16] or ""):match("^%d+:(%d+)$") or "")
  if O.ts and A and A.ts and O.ts <= A.ts then
    O.ts = A.ts + 1
  elseif O.ts then
    local s = agora - O.ts
    if not C.off or s < C.off then C.off = s end
    C.offJan = math.min(C.offJan or s, s)
    if agora - (C.offJanT or 0) >= 3000 then C.off, C.offJan, C.offJanT = C.offJan, nil, agora end
    if A and A.ts then
      local dt = math.min(1000, O.ts - A.ts)
      if dt <= 200 then C.dtMed = C.dtMed and (0.9 * C.dtMed + 0.1 * dt) or dt end
    end
  else
    O.ts = agora - (C.off or 0)
  end
  -- outra cena ou saiu: sem amostras de posicao (quando ele voltar, o boneco comeca de onde ele estiver)
  if O.st == 1 and O.cena == C.cena then O.buf = CO.dl_amostra(A and A.cena == O.cena and A.buf, O) end
  if not A or A.st ~= O.st or A.cena ~= O.cena then
    log("cidade: " .. tostring(O.nome) .. ((O.st == 1) and (" esta na cena " .. tostring(O.cena)) or " saiu da cena") ..
        ((O.st == 1 and O.cena == C.cena) and " (a mesma que eu)" or ""))
  end
  C.O = O
end

function CO.cd_criar_boneco(C, O)
  local T = CO.id("ID_troops.py", "trp_coop_pvp_jogador")
  if not T then
    if not C.semTropa then C.semTropa = true; log("cidade: sem trp_coop_pvp_jogador; sem boneco") end
    return
  end
  if not (O.x and O.y) then return end
  if O.nome and O.nome ~= "" then pcall(game.troop_set_name, T, O.nome) end
  if O.sexo == 0 or O.sexo == 1 then pcall(game.troop_set_type, T, O.sexo) end
  if O.face and O.face:match("^[%xx]+$") then
    for alt = 0, 1 do
      if not pcall(game.troop_set_face_keys, T, O.face, alt) then
        game["s" .. (PF_REG_FACE + alt)] = O.face
        pcall(game.troop_set_face_keys, T, PF_REG_FACE + alt, alt)
      end
    end
  end
  -- v117b: o inventario da tropa = SO o que o agente dele tem (sem as armas padrao da tropa: no salao do lorde o
  -- boneco nascia armado); o cavalo (9o valor) entra no inventario para ele nascer montado, como o outro esta
  local eqs = {}
  for it in tostring(O.eq or ""):gmatch("-?%d+") do eqs[#eqs + 1] = tonumber(it) or -1 end
  local cavItem = eqs[9] or -1
  pcall(game.troop_clear_inventory, T)
  pcall(game.troop_set_inventory_slot, T, 8, -1)        -- o cavalo da batalha anterior ficava no espaco 8
  for i = 1, 9 do
    if (eqs[i] or -1) >= 0 then pcall(game.troop_add_item, T, eqs[i]) end
  end
  -- (sem procurar um agente "ja existente" da tropa, como no duelo: o boneco anterior pode estar sumindo devagar)
  local existente = nil
  local a = existente
  if not a then
    local pos = game.pos.new({ o = vector3.new({ x = O.x, y = O.y, z = O.z or 0 }) })
    pcall(function() pos:rotZ(O.giro or 0) end)
    pcall(game.set_spawn_position, pos)
    game.reg0 = -1
    pcall(game.spawn_agent, T)
    a = co_num(game.reg0) or -1
    if a < 0 then log("cidade: o boneco de " .. tostring(O.nome) .. " nao nasceu"); return end
  end
  -- cada espaco igual ao dele (tira o que ele nao tem, poe o que ele tem)
  for i = 0, 7 do
    local quer = eqs[i + 1]
    if quer then
      local okG, tem = pcall(game.agent_get_item_slot, 0, a, i)
      tem = okG and co_num(tem) or -1
      if tem ~= quer then
        if tem >= 0 then
          if i <= 3 then pcall(game.agent_unequip_item, a, tem, i + 1) else pcall(game.agent_unequip_item, a, tem) end
        end
        if quer >= 0 then
          if i <= 3 then pcall(game.agent_equip_item, a, quer, i + 1) else pcall(game.agent_equip_item, a, quer) end
        end
      end
    end
  end
  -- do meu lado (ninguem o ataca nem ele ataca), sem cair morto; cavalo so se ele esta montado
  local eu = C.eu
  if eu and eu >= 0 then
    local okT, tm = pcall(game.agent_get_team, 0, eu)
    if okT and co_num(tm) then pcall(game.agent_set_team, a, co_num(tm)) end
  end
  pcall(game.agent_ai_set_aggressiveness, a, 0)
  pcall(game.agent_set_no_death_knock_down_only, a, 1)
  local okH, h = pcall(game.agent_get_horse, 0, a)
  h = okH and co_num(h) or -1
  if h >= 0 and cavItem < 0 then
    pcall(game.agent_set_horse, a, -1)
    if not pcall(game.agent_fade_out, h) then pcall(game.remove_agent, h) end
    h = -1
  end
  C.bon, C.cdCav, C.bEq = a, (h >= 0) and h or nil, O.eq
  C.bA, C.bD, C.bW0, C.bW1, C.bT, C.rG, C.humanoDe, C.humano = nil, nil, nil, nil, nil, nil, nil, nil
  log("cidade: boneco de " .. tostring(O.nome) .. " criado (agente " .. a .. (existente and ", ja existia" or "") ..
      ((h >= 0) and ", a cavalo" or "") .. ")")
end

function CO.cd_boneco(C, O)
  local p = C.bon
  if C.bonKo then return end                            -- v118: caido (nocauteado): fica no chao ate ele sair
  local okA, ativo = pcall(game.agent_is_active, p)
  local okV, vivo = pcall(game.agent_is_alive, p)
  if not (okA and ativo == true and okV and vivo == true) then
    C.bon, C.cdCav, C.bEq = nil, nil, nil               -- sumiu (a cena trocou?): nasce de novo
    return
  end
  if C.bT ~= O.t then
    C.bT = O.t
    CO.cd_com(C, CO.dl_acao, p, O, C)
    -- v118: a vida do boneco = a dele (o meu golpe tira aqui na hora; a mensagem seguinte acerta)
    if O.vida and O.vida > 0 and O.vida ~= C.bVida then
      C.bVida = O.vida
      pcall(game.agent_set_hit_points, p, math.floor(O.vida + 0.5), 0)
    end
  end
  CO.cd_com(C, CO.dl_seguir, p, O, C, C.cdCav)
  CO.cd_com(C, CO.dl_conter, p, O, C)
end

function CO.cd_tirar_boneco(C, motivo)
  local p, h = C.bon, C.cdCav
  C.bon, C.cdCav, C.bEq, C.bonKo, C.bVida = nil, nil, nil, nil, nil
  -- v117b: SUMIR DEVAGAR (agent_fade_out). O remove_agent MATA o agente: ele caia morto na tela do outro e o gatilho
  -- de morte do jogo base (ti_on_agent_killed_or_wounded) dava "Invalid Agent ID: -1" (matador -1, opcode 1718)
  if h and h >= 0 then
    if not pcall(game.agent_fade_out, h) then pcall(game.remove_agent, h) end
  end
  if p and p >= 0 then
    if not pcall(game.agent_fade_out, p) then pcall(game.remove_agent, p) end
  end
  log("cidade: boneco tirado (" .. tostring(motivo) .. ")")
end

-- os dois em guerra neste feudo (as duas marcas) e ninguem nocauteado?
function CO.cd_lutando(C)
  local O = C and C.O
  return C and C.guerra and O and O.guerra and not O.ko and not C.ko and true or false
end

-- v118b (teste local): no MESMO time o golpe corpo a corpo atravessa o boneco (so flecha/arremesso pegava, com "voce
-- feriu um aliado") e o nome dele saia verde. Os moradores e guardas tambem sao do time 0, entao o boneco nao pode
-- simplesmente ir para um time inimigo do 0 (os guardas iam atacar). Durante a luta: EU no time 5 (aliado da cidade,
-- inimigo dos reforcos da guarda do time 1, como o 0), o BONECO no time 6 (inimigo so do 5; neutro para a cidade).
-- Fora da luta: os dois de volta ao time de antes.
CO.CD_TIME_EU, CO.CD_TIME_BON = 5, 6
function CO.cd_times(C)
  local quer = CO.cd_lutando(C) and C.bon and not C.bonKo and C.eu and C.eu >= 0
  quer = quer and true or false
  if quer == (C.timesLuta or false) and (not quer or C.timesBon == C.bon) then return end
  local E, B = CO.CD_TIME_EU, CO.CD_TIME_BON
  if quer then
    if not C.timeOrig then
      local okT, tm = pcall(game.agent_get_team, 0, C.eu)
      C.timeOrig = okT and co_num(tm) or 0
    end
    local o = C.timeOrig
    pcall(game.team_set_relation, E, o, 1)
    pcall(game.team_set_relation, E, 1, -1)
    pcall(game.team_set_relation, B, o, 0)
    pcall(game.team_set_relation, B, 1, 0)
    pcall(game.team_set_relation, E, B, -1)
    pcall(game.agent_set_team, C.eu, E)
    pcall(game.agent_set_team, C.bon, B)
    if C.cdCav then pcall(game.agent_set_team, C.cdCav, B) end
    log("cidade: luta: eu no time " .. E .. ", o boneco dele no time " .. B .. " (inimigos; a cidade neutra para ele)")
  else
    local o = C.timeOrig or 0
    if C.eu and C.eu >= 0 then pcall(game.agent_set_team, C.eu, o) end
    if C.bon and not C.bonKo then pcall(game.agent_set_team, C.bon, o) end
    if C.timesLuta then log("cidade: luta acabou: os dois de volta ao time " .. o) end
  end
  C.timesLuta, C.timesBon = quer, quer and C.bon or nil
end

-- golpe numa cidade/castelo/vila. reg0 = -1 = o jogo decide; 0 = sem dano; n = dano n
-- fase 1 (paz): o boneco nao apanha e nao bate. v118 (guerra): o MEU golpe no boneco vale aqui (sem derrubar) e vai
-- para o PC dele; o golpe do boneco em mim nao vale aqui (o PC dele decide e manda, CO.cd_golpes_aplicar)
function coop_cd_golpe(vitima, atacante, dano)
  game.reg0 = -1
  local C = CO.cd
  if not (C and C.bon) then return end
  vitima, atacante = co_num(vitima), co_num(atacante)
  if C.golpeAceito and vitima == C.golpeAceito then return end   -- o golpe que veio do PC dele (abaixo)
  if C.bonKo and vitima == C.bon then return end                 -- a queda do boneco (CO.cd_boneco_cair)
  if vitima ~= C.bon and atacante ~= C.bon and not (C.cdCav and (vitima == C.cdCav or atacante == C.cdCav)) then return end
  game.reg0 = 0
  if vitima ~= C.bon or not (C.eu and atacante == C.eu) or not CO.cd_lutando(C) then return end
  local d = co_num(dano) or 0
  if d <= 0 then return end
  -- "J" = o boneco aqui JA defendia e o golpe passou (lado errado/costas): vale la mesmo que ele defenda
  local okDf, df = pcall(game.agent_get_defend_action, 0, vitima)
  C.golpeSeq = ((C.golpeSeq or 0) + 1) % 1000000
  C.golpesOut = C.golpesOut or {}
  C.golpesOut[#C.golpesOut + 1] = { t = getTime(), txt = string.format("%d.%d.%s", C.golpeSeq, math.floor(d + 0.5),
                                    (okDf and (co_num(df) or 0) > 0) and "J" or "j") }
  C.nGolpesEnv = (C.nGolpesEnv or 0) + 1
  game.reg0 = CO.golpe_local(vitima, d)                -- v132
  C.bVida = nil
  CO.cd_enviar(C, getTime())                                     -- ja vai (nao espera os 50 ms)
end

-- v118: golpes que ele me deu (campo 19: "seq.dano.j|J,..."): cada um uma vez; defendendo = nao conta ("J" conta)
function CO.cd_golpes_aplicar(C, O, txt, agora)
  C.golpesVistos = C.golpesVistos or {}
  for id, d, k in tostring(txt):gmatch("(%d+)%.(%d+)%.([jJ])") do
    if not C.golpesVistos[id] then
      C.golpesVistos[id] = agora
      d = tonumber(d) or 0
      local eu = C.eu
      local podeLutar = C.guerra and O.guerra and not C.ko
      local defendi = k ~= "J" and agora - (C.defT or -1e9) < (CO.BL_DEF_JANELA or 400)
      if podeLutar and d > 0 and eu and eu >= 0 and not defendi then
        local okH, hp = pcall(game.store_agent_hit_points, 0, eu, 1)
        hp = okH and co_num(hp) or 0
        if d >= hp then
          -- nocaute: nao deixa o jogo derrubar o jogador numa cena de cidade (cada missao trata a queda de um jeito);
          -- fica com 1 de vida, avisa o outro PC (marca k) e e expulso para o mapa em 2 s
          pcall(game.agent_set_hit_points, eu, 1, 1)
          C.ko = agora
          CO.cd_enviar(C, agora)
          local nomeF = C.centro and co_nome_party(C.centro) or "?"
          pcall(game.display_message, TR("Voce foi nocauteado por " .. tostring(O.nome) .. " e expulso de " .. nomeF .. ".",
            "You were knocked out by " .. tostring(O.nome) .. " and thrown out of " .. nomeF .. ".",
            tostring(O.nome) .. " sizi bay\196\177ltt\196\177 ve " .. nomeF .. " d\196\177\197\159\196\177na at\196\177ld\196\177n\196\177z."), 0xFF6666)
          log("cidade: fui nocauteado por " .. tostring(O.nome) .. " em " .. nomeF .. "; expulso para o mapa em 2 s")
        else
          local quem = C.bon
          if quem then
            local okQ, vq = pcall(game.agent_is_alive, quem)
            if not (okQ and vq == true) then quem = nil end
          end
          C.golpeAceito = eu
          pcall(game.agent_deliver_damage_to_agent, quem or eu, eu, d)
          C.golpeAceito = nil
        end
        C.nGolpesRec = (C.nGolpesRec or 0) + 1
      elseif defendi then
        C.nGolpesDef = (C.nGolpesDef or 0) + 1
      end
    end
  end
  for id, t in pairs(C.golpesVistos) do if agora - t > 10000 then C.golpesVistos[id] = nil end end
end

-- v118: ele foi nocauteado: o boneco dele cai aqui (derrubado por mim: o gatilho de queda do jogo base tem matador)
function CO.cd_boneco_cair(C)
  local p = C.bon
  C.bonKo = true
  local nomeF = C.centro and co_nome_party(C.centro) or "?"
  local nome = (C.O and C.O.nome) or "?"
  pcall(game.display_message, TR(nome .. " foi nocauteado e expulso de " .. nomeF .. ".", nome .. " was knocked out and thrown out of " .. nomeF .. ".",
    nome .. " bay\196\177ld\196\177 ve " .. nomeF .. " d\196\177\197\159\196\177na at\196\177ld\196\177."), 0x66FF66)
  log("cidade: " .. nome .. " nocauteado; o boneco dele cai aqui")
  if p and C.eu and C.eu >= 0 then
    pcall(game.agent_set_no_death_knock_down_only, p, 1)
    pcall(game.agent_deliver_damage_to_agent, C.eu, p, 1000)
  end
end

-- v118: nocauteado: sai da cena direto para o mapa (como o "Sair" da cidade, mas sem passar pelo menu)
function CO.cd_expulsar(C)
  if C.centro then pcall(coop_cidade_sair, C.centro, 0) end
  local m = CO.menu("menu_auto_return_to_map")
  local okM = m and pcall(game.jump_to_menu, m)
  local okF = pcall(game.finish_mission, 0)
  log("cidade: expulso para o mapa (menu " .. tostring(okM) .. ", fim da missao " .. tostring(okF) .. ")")
end

-- de volta ao mapa: avisa o outro PC que sai da cena
function CO.cd_fim(motivo)
  local C = CO.cd
  if not C then return end
  CO.cd = nil
  C.sair = true
  CO.cd_enviar(C, getTime())
  log("cidade: sai da cena " .. tostring(C.cena) .. " (" .. tostring(motivo) .. ")")
end

-- =====================================================================================================
-- [yama-1] BATALHAS ORFAS - correcao local (nao e do autor do mod). Procure "[yama" para ver tudo o que mudou.
-- Os 4 crashes de 12/12/2026 (EXCEPTION_ACCESS_VIOLATION em mbGame::getPartyRelation, chamado por
-- mbGame::startEncounter <- mbParty::frameMove e pela tela do mapa) tinham a mesma causa: um grupo B continuava
-- "em batalha" no mapa (mbEvent) com um grupo que ja tinha sido REMOVIDO. Quando outro grupo (ou o jogador) chega
-- perto de B, o motor le o oponente de B sem conferir se ele existe e o jogo cai. Visto nos dumps (pdb do WSE2):
--   14:52  B=361 em batalha com 695 (fantasma, removido)   15:11  B=566 em batalha com 344 (removido pelo jogo)
--   15:29  oponente 699 removido (tela do mapa)             15:57  B=579 em batalha com 543 (fantasma, removido)
-- O que esta parte faz:
--   1) remover_seguro: antes de remover um grupo que e um dos lados de uma batalha, tira da batalha todos que
--      estao nela (o outro lado e quem entrou junto), nao so o oponente;
--   2) varredura: todo tick do mapa confere alguns grupos (PASSO por tick) e, depois de um tempo sem tick (menu,
--      cidade, batalha, carregar) e antes de cada salvamento, confere todos. Quem esta em batalha com um grupo que
--      nao existe sai da batalha; a IA que aponta para um grupo que nao existe volta a ficar parada.
-- v121: party_leave_cur_battle -> mbParty::leaveBattle -> mbEvent::end NAO era seguro: ver COOP_YAMA.sair.
-- Sem "local" aqui fora: o corpo principal deste arquivo ja esta no limite de 200 variaveis locais do Lua 5.1
-- (uma local a mais aqui fora e o main.lua inteiro deixa de carregar). Tudo fica na tabela global COOP_YAMA.
-- =====================================================================================================
COOP_YAMA = { versao = 1, MAX_ID = 3000, PASSO = 100, LACUNA = 1000,
              prox = 0, ultTick = nil, corrigidos = 0, avisos = 0, varreduras = 0,
              -- v117: ai_bhvr_travel_to_party 1, patrol_party 3, attack_party 4, avoid_party 5, negotiate_party 7,
              -- escort_party 10, driven_by_party 11 (header_parties)
              SEGUE_GRUPO = { [1] = true, [3] = true, [4] = true, [5] = true, [7] = true, [10] = true, [11] = true } }

function COOP_YAMA.num(v)
  v = tonumber(v)
  return v and math.floor(v) or -1
end

-- o grupo p existe? party_is_active tambem e falso para grupo escondido (pf_disabled) ou sem nome no mapa, que
-- existem; party_slot_ge so falha quando o id nao existe (o motor escreve "Invalid Party ID" uma vez no log).
function COOP_YAMA.existe(p)
  if not p or p < 0 then return false end
  local okA, ativo = pcall(game.party_is_active, p)
  if okA and ativo == true then return true end
  -- v129: a lista de grupos do motor tem os escondidos e nao tem os removidos (medido no jogo), sem escrever nada na tela.
  -- O party_slot_ge abaixo escrevia "SCRIPT ERROR: Invalid Party ID" quando o grupo nao existia mais
  local tem, n = false, 0
  local okI = pcall(function()
    for id in game.partiesI() do
      n = n + 1
      if id == p then tem = true; break end
    end
  end)
  if okI and n > 0 then return tem end
  local okS, tem2 = pcall(game.party_slot_ge, p, 0, -1000000000)
  return okS and tem2 == true
end

function COOP_YAMA.aviso(msg)
  COOP_YAMA.avisos = COOP_YAMA.avisos + 1
  if COOP_YAMA.avisos <= 300 then log("yama: " .. msg) end
end

-- v121 (logs de 22/12: 2 crashes em startEncounter -> getPartyRelation): UNICO lugar que tira um grupo de uma batalha.
-- O motor guarda no grupo so o NUMERO da vaga da batalha. party_leave_cur_battle encerra a batalha que estiver nessa
-- vaga, sem conferir se o grupo e um dos lados nem se ela ja acabou, e devolve a vaga a lista das livres. Vaga
-- devolvida duas vezes = duas batalhas na mesma vaga: os grupos da primeira ficam "em batalha" com os lados da segunda
-- (e, quando esses somem, com um grupo que nao existe: quem encosta neles derruba o jogo). Por isso so sai quem e
-- MESMO um dos lados (o oponente tambem aponta para ele), e nunca a batalha do meu grupo: a do encontro e o motor
-- que encerra. comigo = true: quem chama garante que nao ha encontro aberto. Devolve true se ele saiu.
function COOP_YAMA.oponente(id)
  local okB, op = pcall(game.party_get_battle_opponent, 0, id)
  return okB and COOP_YAMA.num(op) or -1
end

function COOP_YAMA.anexo(id)
  local okT, at = pcall(game.party_get_attached_to, 0, id)
  return okT and COOP_YAMA.num(at) or -1
end

function COOP_YAMA.sair(id, comigo)
  local Y = COOP_YAMA
  local mp = game.const.p_main_party or 0
  if Y.anexo(id) >= 0 then
    -- anexado a quem luta (ajudante): aqui o motor so o desanexa, a batalha continua
    if id == mp then return false end
    return (pcall(game.party_leave_cur_battle, id))
  end
  local op = Y.oponente(id)
  if op < 0 or op == id then return false end
  if (id == mp or op == mp) and not comigo then return false end
  if Y.oponente(op) ~= id then return false end
  pcall(game.party_leave_cur_battle, id)
  return true
end

-- quantos grupos soltos dizem estar em batalha com op
function COOP_YAMA.quantos_com(op)
  local Y, n = COOP_YAMA, 0
  for p = 0, Y.MAX_ID do
    local okA, ativo = pcall(game.party_is_active, p)
    if okA and ativo == true and Y.oponente(p) == op and Y.anexo(p) < 0 then n = n + 1 end
  end
  return n
end

-- confere UM grupo; devolve quantas correcoes fez
function COOP_YAMA.conferir(id)
  local Y = COOP_YAMA
  local okA, ativo = pcall(game.party_is_active, id)
  if not (okA and ativo == true) then return 0 end
  local n = 0
  -- oponente: -1 = sem batalha, -2 = so olhando a batalha de outros (o motor nao deixa ver os lados)
  local okB, op = pcall(game.party_get_battle_opponent, 0, id)
  op = okB and Y.num(op) or -1
  if op > Y.MAX_ID then op = -1 end
  -- v119 (teste local): lordes que entraram na batalha do fantasma ficavam "em batalha com 736" (fantasma ja
  -- removido) para sempre: o party_leave_cur_battle nao soltava e cada conferida (Y.existe -> party_slot_ge num id que
  -- nao existe) escrevia "SCRIPT ERROR: Invalid Party ID: 736" na tela, 2x por segundo. Agora: grupo que sumiu fica
  -- anotado por 60 s (nao pergunta de novo ao motor), o grupo tambem e desanexado (quem ajuda numa batalha fica
  -- anexado a quem ajuda) e o aviso sai uma vez por grupo
  Y.mortos = Y.mortos or {}
  local agoraY = getTime()
  -- v119e (teste local: "SCRIPT ERROR: Invalid Party ID: 469 / 392" na tela do PC2): o Y.existe (party_slot_ge) escreve
  -- o erro na tela quando o grupo nao existe. Para o oponente da batalha basta o party_is_active (silencioso): um
  -- oponente inativo (removido) nao serve para batalha nenhuma; so o fantasma pode estar escondido de proposito
  -- v120b: DESFEITO. No 1o teste da v120 os dois jogos fecharam sozinhos (sem erro) logo depois de carregar/salvar o
  -- mundo = a varredura completa: oponente escondido (existe, mas inativo) era dado como removido e o grupo saia da
  -- batalha. Volta o Y.existe (testado em jogo); o Y.mortos (60 s) limita o "Invalid Party ID" a 1 por minuto por grupo
  local function opVivo(p)
    return Y.existe(p)
  end
  local morto = op >= 0 and op ~= id and ((Y.mortos[op] and agoraY - Y.mortos[op] < 60000) or not opVivo(op))
  Y.orfaLog = Y.orfaLog or {}
  if op >= 0 and not morto and Y.orfaLog[id] then Y.orfaLog[id] = nil end    -- o numero op voltou a ser de um grupo vivo
  if morto and id ~= (game.const.p_main_party or 0) then
    Y.mortos[op] = Y.mortos[op] or agoraY
    if Y.orfaLog[id] ~= op then                                    -- v121: UMA tentativa por grupo e oponente
      Y.orfaLog[id] = op
      local at = Y.anexo(id)
      if at == op then
        pcall(game.party_leave_cur_battle, id)
        pcall(game.party_detach, id)
      elseif at < 0 and Y.quantos_com(op) == 1 then
        pcall(game.party_leave_cur_battle, id)                     -- so ele: e o lado que sobrou da batalha
      end                                                          -- varios: marcas velhas, encerrar estragaria outra batalha
      local saiu = Y.oponente(id) ~= op
      if at < 0 or at == op then
        pcall(game.party_set_ai_behavior, id, 0)                   -- ai_bhvr_hold: o jogo escolhe outra coisa depois
        pcall(game.party_set_ai_object, id, -1)
      end
      if saiu then n = n + 1; Y.orfaLog[id] = nil end               -- era mesmo um lado: se acontecer de novo, solta de novo
      Y.aviso(string.format("batalha orfa: o grupo %d estava em batalha com o grupo %d, que nao existe mais; %s", id, op,
        saiu and "saiu da batalha" or "marca velha, nao mexo (some ao carregar o save)"))
    end
  end
  -- v117: o "objeto" da IA so e um grupo nos comportamentos que seguem um grupo; nos outros (parado, ir a um ponto,
  -- patrulhar um lugar...) o campo tem lixo (ex.: 1065353216 = 1.0 em float) e o Y.existe escrevia
  -- "Invalid Party ID: 1065353216" na tela a cada varredura
  local okC, bh = pcall(game.get_party_ai_behavior, 0, id)
  bh = okC and Y.num(bh) or -1
  local okI, ob = false, -1
  if Y.SEGUE_GRUPO[bh] then okI, ob = pcall(game.get_party_ai_object, 0, id) end
  ob = okI and Y.num(ob) or -1
  if ob > Y.MAX_ID then ob = -1 end
  if ob >= 0 and ob ~= id and not Y.existe(ob) then
    pcall(game.party_set_ai_object, id, -1)
    pcall(game.party_set_ai_behavior, id, game.const.ai_bhvr_hold or 0)
    n = n + 1
    Y.aviso(string.format("IA orfa: o grupo %d ia atras do grupo %d, que nao existe mais; ficou parado", id, ob))
  end
  Y.corrigidos = Y.corrigidos + n
  return n
end

function COOP_YAMA.varrer_tudo(motivo)
  local Y = COOP_YAMA
  local n = 0
  for id = 0, Y.MAX_ID do n = n + Y.conferir(id) end
  Y.varreduras = Y.varreduras + 1
  if n > 0 then log(string.format("yama: varredura completa (%s): %d correcao(oes)", tostring(motivo), n)) end
  return n
end

-- todo tick do mapa (mundo_tick): depois de LACUNA ms sem tick, ou no primeiro tick do mundo, confere todos;
-- senao confere PASSO grupos (uma volta completa a cada ~30 ticks, ~0,25 s)
function COOP_YAMA.tick(agora)
  local Y = COOP_YAMA
  agora = tonumber(agora) or 0
  local ult = Y.ultTick
  Y.ultTick = agora
  if not ult or agora < ult or agora - ult > Y.LACUNA then
    Y.varrer_tudo(ult and "volta ao mapa" or "primeiro tick do mapa")
    Y.prox = 0
    return
  end
  local fim = math.min(Y.prox + Y.PASSO - 1, Y.MAX_ID)
  for id = Y.prox, fim do Y.conferir(id) end
  if fim >= Y.MAX_ID then Y.prox = 0 else Y.prox = fim + 1 end
end

-- chamado por remover_seguro ANTES de remover g: se g e um dos dois lados de uma batalha, todos os grupos dessa
-- batalha saem dela (o outro lado, quem entrou junto de um dos lados). Antes so g e o oponente saiam.
function COOP_YAMA.soltar_batalha(g)
  local Y = COOP_YAMA
  local okO, op = pcall(game.party_get_battle_opponent, 0, g)
  op = okO and Y.num(op) or -1
  if op < 0 then return 0 end                                   -- g fora de batalha (ou so olhando): nada a fazer
  local okR, rr = pcall(game.party_get_battle_opponent, 0, op)
  if not (okR and Y.num(rr) == g) then return 0 end             -- g nao e um dos dois lados: nada fica orfao
  local mp = game.const.p_main_party or 0
  if g == mp or op == mp then return 0 end                      -- v121: a batalha do meu encontro e o motor que encerra
  local n = 0
  for id = 0, Y.MAX_ID do
    if id ~= g then
      local okA, ativo = pcall(game.party_is_active, id)
      if okA and ativo == true then
        local okB, ob = pcall(game.party_get_battle_opponent, 0, id)
        ob = okB and Y.num(ob) or -1
        local okT, at = pcall(game.party_get_attached_to, 0, id)
        at = okT and Y.num(at) or -1
        if at >= 0 and ob >= 0 and (at == g or at == op) then   -- ajudante de um dos lados: so desanexa
          pcall(game.party_leave_cur_battle, id)
          if at == g then pcall(game.party_detach, id) end        -- v119: ajudante anexado a g
          n = n + 1
        end
      end
    end
  end
  if Y.sair(g) then n = n + 1 end                                 -- v121: encerra UMA vez (solta g e op juntos)
  if n > 0 then log(string.format("yama: remover grupo %d: %d grupo(s) da mesma batalha sairam dela antes", g, n)) end
  return n
end

-- usado no resultado da batalha conjunta (antes era soltar_do_fantasma + remove_party direto, sem tirar da batalha)
function COOP_YAMA.remover(g)
  return remover_seguro(g)
end

-- =====================================================================================================
-- v121: GADO DO OUTRO JOGADOR (relato de 22/12: "the stolen cow appears as something else")
-- Uma manada (roubada, comprada ou de missao) so e criada no PC do jogador dela. Cada PC manda as suas no batimento
-- ("|gd|id:cabecas:x100:y100,...") e o outro mostra uma manada de verdade no mapa, so como imagem: nao tem
-- slot_party_type de gado (os scripts do jogo nao a contam, compram nem apagam), nao abre menu e nao vai para o save.
-- Marca 909 = 7348 (a mesma dos "Bandidos" de imagem): limpar_orfas remove as que sobrarem.
-- =====================================================================================================
COOP_GADO = { TIPO = 17, MARCA = 909, VALOR = 7348, VER2 = 30 * 30, LARGA2 = 34 * 34, MAX = 8, ids = {}, img = {}, t = -1e9 }

function COOP_GADO.slot(id, n)
  local ok, v = pcall(game.party_get_slot, 0, id, n)
  return ok and tonumber(v) or nil
end

function COOP_GADO.vivo(id)
  local ok, viva = pcall(game.party_is_active, id)
  return ok and viva == true
end

-- id e a imagem de uma manada do outro jogador?
function COOP_GADO.imagem(id)
  local G = COOP_GADO
  for _, I in pairs(G.img) do
    if I.id == id then return G.vivo(id) and G.slot(id, G.MARCA) == G.VALOR end
  end
  return false
end

-- id e uma manada minha?
function COOP_GADO.manada(id)
  local G = COOP_GADO
  return G.vivo(id) and G.slot(id, 0) == G.TIPO
end

-- varredura da replica: true = nao entra na replica
function COOP_GADO.anotar(scan, id, tipo)
  local G = COOP_GADO
  if tonumber(tipo) == G.TIPO then
    scan.gado = scan.gado or {}
    scan.gado[#scan.gado + 1] = id
    return true
  end
  return G.imagem(id)
end

function COOP_GADO.texto()
  local G, p = COOP_GADO, {}
  for _, id in ipairs(G.ids) do
    if #p >= G.MAX then break end
    if G.manada(id) and pcall(game.party_get_position, 0, id) then
      local x, y = game.pos0.o.x, game.pos0.o.y
      local okN, n = pcall(game.party_get_num_companions, 0, id)
      n = okN and tonumber(n) or 0
      if n > 0 then p[#p + 1] = string.format("%d:%d:%.0f:%.0f", id, n, x * 100, y * 100) end
    end
  end
  return "|gd|" .. table.concat(p, ",")
end

function COOP_GADO.tirar(k)
  local G = COOP_GADO
  local I = G.img[k]
  if I and G.imagem(I.id) then remover_seguro(I.id) end
  G.img[k] = nil
end

function COOP_GADO.limpar()
  local ks = {}
  for k in pairs(COOP_GADO.img) do ks[#ks + 1] = k end
  for _, k in ipairs(ks) do COOP_GADO.tirar(k) end
end

-- mundo carregado agora. O mundo do PC2 vem do save do host, com as manadas DELE: la elas viram imagens
function COOP_GADO.mundo_novo()
  local G = COOP_GADO
  G.img, G.ids, G.t = {}, {}, -1e9
  G.purga = not G.volta
  G.volta = nil
end

function COOP_GADO.criar(n, x, y)
  local G, c = COOP_GADO, game.const
  if not c.pt_cattle_herd then return nil end
  if not pcall(game.spawn_around_party, c.p_main_party or 0, c.pt_cattle_herd) then return nil end
  local id = tonumber(game.reg0)
  if not id or id <= 0 then return nil end
  pcall(game.party_set_slot, id, G.MARCA, G.VALOR)
  pcall(game.party_set_ai_initiative, id, 0)
  pcall(game.party_set_ai_behavior, id, c.ai_bhvr_hold or 0)
  local I = { id = id, x = x, y = y }
  G.cabecas(I, n)
  G.por(I, x, y)
  log("gado do outro jogador no mapa (grupo " .. id .. ", " .. n .. " cabecas)")
  return I
end

function COOP_GADO.cabecas(I, n)
  if I.n == n then return end
  I.n = n
  pcall(game.party_clear, I.id)
  pcall(game.party_add_members, I.id, game.const.trp_cattle or 24, n)
end

function COOP_GADO.por(I, x, y)
  I.x, I.y = x, y
  pcall(game.party_set_position, I.id, game.pos.new({ o = vector3.new({ x = x, y = y, z = 0 }) }))
end

-- a cada tick do mapa com o outro jogador presente; txt = nil: versao antiga do mod la
function COOP_GADO.receber(txt, agora, papel)
  local G = COOP_GADO
  if not txt then return end
  if G.purga then
    G.purga = nil
    if papel == "join" then
      local n = 0
      for id = 1, 3000 do
        if G.manada(id) then remover_seguro(id); n = n + 1 end
      end
      if n > 0 then log("gado: " .. n .. " manada(s) do mundo do host passam a ser so imagem aqui") end
    end
  end
  if agora - G.t >= 500 or agora < G.t then
    G.t = agora
    local vem = {}
    if not pcall(game.party_get_position, 0, game.const.p_main_party or 0) then return end
    local mx, my = game.pos0.o.x, game.pos0.o.y
    for k, n, x, y in txt:gmatch("(%d+):(%d+):(%-?%d+):(%-?%d+)") do
      k, n, x, y = tonumber(k), tonumber(n), tonumber(x) / 100, tonumber(y) / 100
      local d2 = (x - mx) * (x - mx) + (y - my) * (y - my)
      local I = G.img[k]
      if I and not G.imagem(I.id) then G.img[k] = nil; I = nil end
      if d2 <= (I and G.LARGA2 or G.VER2) then
        vem[k] = true
        if not I then I = G.criar(n, x, y); G.img[k] = I end
        if I then G.cabecas(I, n); I.ax, I.ay = x, y end
      end
    end
    local fora = {}
    for k in pairs(G.img) do if not vem[k] then fora[#fora + 1] = k end end
    for _, k in ipairs(fora) do G.tirar(k) end
  end
  -- anda aos poucos ate a ultima posicao recebida
  for _, I in pairs(G.img) do
    local dx, dy = (I.ax or I.x) - I.x, (I.ay or I.y) - I.y
    local d2 = dx * dx + dy * dy
    if d2 > 9 then G.por(I, I.ax, I.ay)
    elseif d2 > 0.0001 and G.imagem(I.id) then G.por(I, I.x + dx * 0.1, I.y + dy * 0.1) end
  end
end

log("yama-1 ativo: batalhas orfas e IA orfa sao corrigidas (COOP_YAMA)")
-- ===================================================================================== fim do [yama-1]

local errosMundo = 0
game.OnWorldTrigger = function(data)
  if CO.batalha and CO.batalha.fase == "mapa" then     -- v62: indo para a batalha entre jogadores
    local okB, errB = pcall(CO.batalha_mapa, getTime())
    if not okB then log("batalha: erro ao sair do mapa: " .. tostring(errB)); CO.batalha.fase = "saindo" end
    return
  end
  if CO.batalha and CO.batalha.fase == "saindo" then return end   -- v69: nada de menus por cima do de saida
  if CO.batalha and CO.batalha.loc and (CO.batalha.fase == "missao" or CO.batalha.fase == "fim") then
    -- v100: estou no mapa mas a batalha/duelo nao voltou pelo menu (no teste das 19:21 a do PC1 fechou em 1 s)
    local okR, errR = pcall(CO.dl_reentrar, CO.batalha)
    if not okR then log("batalha: erro ao reabrir: " .. tostring(errR)); pcall(CO.dl_volta, CO.batalha) end
    return
  end
  if CO.batalha and (CO.batalha.fase == "copia" or CO.batalha.fase == "local") then
    -- v95: o menu da espera fechou com a batalha rodando: reabre. v96: idem com o duelo pronto para abrir
    local agoraC = getTime()
    if agoraC - (CO.batalha.reabreT or -1e9) > 1000 then
      CO.batalha.reabreT = agoraC
      local m = CO.menu("menu_coop_ir_batalha")
      if m then pcall(game.jump_to_menu, m) end
    end
    return
  end
  do
    local okT, feito = pcall(CO.tn_mapa)                -- v120f: a luta do torneio voltou ao mapa
    if okT and feito then return end
  end
  local ok, err = pcall(mundo_tick, data)
  if not ok and errosMundo < 5 then
    errosMundo = errosMundo + 1
    log("erro no mapa: " .. tostring(err))
  end
end

escrever("coop_out.txt", "")   -- nada de posicao velha de outra sessao
escrever("coop_snap_out.txt", "")
log("fim da inicializacao")

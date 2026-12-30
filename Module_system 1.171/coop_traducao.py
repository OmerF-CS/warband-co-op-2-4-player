# -*- coding: utf-8 -*-
# v89c: IDIOMA DO MOD independente do idioma do jogo.
# O texto do coop no codigo e INGLES; a tabela coop_textos.COOP_EN_PT da o portugues. Na hora de mostrar, o jogo
# pergunta ao Lua (coop_en -> reg63: 1 ingles, 0 portugues, 2 turco (v114, tabela COOP_EN_TR); o Lua le
# lua\coop_idioma.txt, gravado pelo coop_launcher)
# e guarda o texto certo num registrador de texto. Nao usa languages\ (que segue o idioma do JOGO).
#   - menus coop_*: o texto do menu vira {s50} e cada opcao coop_* {s51}..; o bloco roda no inicio do menu
#   - dialogos coop_j_*: o texto vira {s50}.. (um registrador por fala); o bloco roda na condicao da fala
#   - operacoes (telas, mensagens): um argumento "@<ingles>" vira "@{!}{s63}", com o bloco logo antes
from header_common import *
from header_operations import *
from coop_textos import COOP_EN_PT, COOP_EN_TR


def _bloco(reg, en):
    """v114: reg63 = 1 ingles, 2 turco (sem o turco na tabela: ingles), 0 portugues"""
    pt = COOP_EN_PT[en]
    tr = COOP_EN_TR.get(en, en)
    return [(assign, reg63, 0),
            (lua_set_top, 0),
            (lua_call, "@coop_en", 0),
            (lua_set_top, 0),
            (try_begin),
              (eq, reg63, 1),
              (str_store_string, reg, "@" + en),
            (else_try),
              (eq, reg63, 2),
              (str_store_string, reg, "@" + tr),
            (else_try),
              (str_store_string, reg, "@" + pt),
            (try_end)]


def _texto_bilingue(a):
    return isinstance(a, str) and a.startswith("@") and a[1:] in COOP_EN_PT


def ops_bilingue(ops):
    """Troca, numa lista de operacoes, todo argumento "@<texto do coop>" por "@{!}{s63}" com o bloco antes."""
    if not isinstance(ops, list):
        return ops
    out = []
    for op in ops:
        if isinstance(op, tuple) and len(op) > 1:
            args = list(op)
            idx = [i for i in range(1, len(args)) if _texto_bilingue(args[i])]
            for i in idx:
                out += _bloco(s63, args[i][1:])
                args[i] = "@{!}{s63}"
                break                     # um texto por operacao (s63 serve uma vez)
            out.append(tuple(args))
        else:
            out.append(op)
    return out


def menus_bilingue(menus):
    out = []
    for m in menus:
        m = list(m)
        if m[0].startswith("coop"):
            pre = []
            if m[2] in COOP_EN_PT:
                pre += _bloco(s50, m[2])
                m[2] = "{!}{s50}"
            reg = s51
            novas = []
            for o in m[5]:
                o = list(o)
                if o[0].startswith("coop") and o[2] in COOP_EN_PT:
                    pre += _bloco(reg, o[2])
                    o[2] = "{!}{s%d}" % reg
                    reg += 1
                o[1] = ops_bilingue(list(o[1]))
                o[3] = ops_bilingue(list(o[3]))
                novas.append(tuple(o))
            m[5] = novas
            m[4] = pre + ops_bilingue(list(m[4]))
        out.append(tuple(m))
    return out


def dialogos_bilingue(dialogs):
    out = []
    reg = s50
    for d in dialogs:
        d = list(d)
        estados = str(d[1]) + str(d[4])
        if "coop_j" in estados and d[3] in COOP_EN_PT:
            d[2] = list(d[2]) + _bloco(reg, d[3])
            d[3] = "{!}{s%d}" % reg
            reg = s50 if reg >= s61 else reg + 1
        out.append(d)
    return out


def presentations_bilingue(presentations):
    out = []
    for p in presentations:
        p = list(p)
        if p[0] == "game_start" or p[0].startswith("coop"):
            gatilhos = []
            for g in p[3]:
                g = list(g)
                g[1] = ops_bilingue(list(g[1]))
                gatilhos.append(tuple(g))
            p[3] = gatilhos
        out.append(tuple(p))
    return out


def scripts_bilingue(scripts):
    out = []
    for s in scripts:
        s = list(s)
        s[1] = ops_bilingue(list(s[1]))
        out.append(tuple(s))
    return out


def templates_bilingue(templates):
    out = []
    for t in templates:
        t = list(t)
        if t[0].startswith("coop"):
            gatilhos = []
            for g in t[5]:
                g = list(g)
                g[3] = ops_bilingue(list(g[3]))
                g[4] = ops_bilingue(list(g[4]))
                gatilhos.append(tuple(g))
            t[5] = gatilhos
        out.append(tuple(t))
    return out

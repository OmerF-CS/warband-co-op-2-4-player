# -*- coding: utf-8 -*-
# Teste dos jogadores 3 e 4 sem o jogo: abre auxiliares de verdade (um processo por jogador, conexao TCP local) e faz o
# papel do jogo escrevendo/lendo os arquivos coop_*.txt.     python2.7 testes/teste_extras.py
from __future__ import print_function
import os, re, shutil, socket, subprocess, sys, tempfile, time
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

if os.name == "nt":
    import ctypes
    replace_file_windows = ctypes.WinDLL("kernel32", use_last_error=True).MoveFileExW

def replace_file(source, destination):
    if os.name != "nt":
        os.rename(source, destination)
        return
    for _ in range(20):
        if replace_file_windows(unicode(source), unicode(destination), 1):
            return
        error = ctypes.get_last_error()
        if error not in (5, 32):  # arquivo em uso pelo auxiliar
            break
        time.sleep(0.01)
    raise ctypes.WinError(error)

def porta_livre():
    s = socket.socket(); s.bind(("127.0.0.1", 0)); p = s.getsockname()[1]; s.close(); return p

class PC(object):
    n = 0
    def __init__(self, base, nome, versao="v136x1"):
        self.nome = nome
        self.lua = os.path.join(base, nome, "Modules", "warband_coop", "lua")
        self.sav = os.path.join(base, nome, "saves")
        self.tools = os.path.join(base, nome, "tools")
        for d in (self.lua, self.sav, self.tools): os.makedirs(d)
        for f in ("coop_helper.py", "coop_extras.py"): shutil.copy(os.path.join(RAIZ, "coop_tools", f), self.tools)
        self.w("main.lua", 'log("main.lua %s carregado (x)")' % versao)
        PC.n += 1
        env = dict(os.environ, COOP_TESTE_MODULO="warband_coop", COOP_TESTE_INSTANCIA=str(PC.n))
        self.p = subprocess.Popen([sys.executable, os.path.join(self.tools, "coop_helper.py"), "--luadir", self.lua, "--savedir", self.sav,
                                   "--relancado"], env=env, stdout=open(os.devnull, "w"), stderr=open(os.path.join(base, nome, "err.txt"), "w"))
        ate(lambda: self.st("state") == "idle", nome + " abriu")
    def w(self, f, t):
        tmp = os.path.join(self.lua, f + ".tmp")
        with open(tmp, "wb") as output:
            output.write(t)
        replace_file(tmp, os.path.join(self.lua, f))
    def r(self, f):
        try: return open(os.path.join(self.lua, f), "rb").read()
        except IOError: return ""
    def st(self, k):
        m = re.search(r"(?m)^%s=([^\r\n]*)" % k, self.r("coop_status.txt")); return m.group(1) if m else None
    def cmd(self, c): PC.n += 1; self.w("coop_cmd.txt", "%d|%s\r\n" % (PC.n, c))
    def fim(self):
        if self.p.poll() is None: self.p.kill()
        self.p.wait()

def ate(f, nome, s=12):
    t = time.time()
    while time.time() - t < s:
        if f(): print("ok   ", nome); return
        time.sleep(0.05)
    raise AssertionError("FALHOU: " + nome)

def hb(x, nome, dono, ep, extra="", mid=77, est=""):
    return ("pos|%.2f|2.00|9|clk|1.000|0.5|andando|own|%s|%d|5|0|ban|7|rk|n=%s;k=14;sp=0;vas=1|nm|%s|tp|5.9|cap|3|4|eq|1|ts|5.9|mov|1%s|pres||mid|%d%s"
            % (x, dono, ep, nome, nome, extra, mid, est))

def main():
    base = tempfile.mkdtemp(); pcs = []; porta = porta_livre()
    try:
        def novo(n, **k): p = PC(base, n, **k); pcs.append(p); return p
        h, p2, p3, p4 = novo("host"), novo("p2"), novo("p3"), novo("p4")
        entra = lambda p: p.cmd("join|127.0.0.1|%d" % porta)
        mundo = os.urandom(300000)
        # ---- sem o arquivo: continua sendo de 2
        h.cmd("host|%d" % porta); ate(lambda: h.st("state") == "waiting", "host esperando")
        open(os.path.join(h.sav, "sg00.sav"), "wb").write(mundo)
        h.cmd("mundo_salvo")
        entra(p2); ate(lambda: p2.st("state") == "connected" and h.st("peer") == "1", "jogador 2 conectado")
        entra(p3); time.sleep(1.5)
        assert p3.st("pid") == "2" and h.st("extras") == "0"; print("ok    padrao: 3o jogador nao entra")
        # ---- ligado
        p3.cmd("stop"); time.sleep(0.3); h.w("coop_max_jogadores.txt", "3"); time.sleep(1)   # (a conexao desistente sai da fila)
        entra(p3); ate(lambda: p3.st("pid") == "3" and h.st("extras") == "1", "jogador 3 entrou")
        entra(p4); ate(lambda: p4.st("detail") == "full", "limite 3: jogador 4 recusado")
        h.w("coop_max_jogadores.txt", "4")
        entra(p4); ate(lambda: p4.st("pid") == "4" and h.st("extras") == "2", "jogador 4 entrou")
        for p in (p2, p3, p4):
            ate(lambda: os.path.exists(os.path.join(p.sav, "sg08.sav")) and open(os.path.join(p.sav, "sg08.sav"), "rb").read() == mundo, p.nome + " recebeu o mundo igual")
        p5 = novo("p5"); entra(p5); ate(lambda: p5.st("detail") == "full", "5o jogador: cheio"); p5.fim()
        excess = socket.create_connection(("127.0.0.1", porta), 5)
        try:
            excess.sendall("D|warband_coop\nV|v136x1\n")
            reply = ""
            while "\n" not in reply:
                chunk = excess.recv(4096)
                assert chunk, reply
                reply += chunk
            assert reply == "N|full\n", reply
        finally:
            excess.close()
        for p in (p2, p3, p4): p.cmd("loaded")
        # ---- posicoes de todos para todos
        host_name = u"Anfitri\u00e3o".encode("utf-8")
        guest_name = u"\u00dc\u00e7\u00fcnc\u00fc".encode("utf-8")
        h.w("coop_out.txt", hb(1, host_name, "host", 0, "|x|1", est="|est|dialogo:-2|ev|99|duelo|"))
        p2.w("coop_out.txt", hb(2, "Dois", "host", 0, "|mx|500|falta|501|col|"))
        p3.w("coop_out.txt", hb(3, guest_name, "host", 0, "|mx|510|falta|501,502|col|400"))
        p4.w("coop_out.txt", hb(4, "Quatro", "host", 0, "|mx|505|falta|503|col|"))
        for p, vistos in ((h, (3, 4)), (p2, (3, 4)), (p3, (2, 4)), (p4, (2, 3))):
            for v in vistos: ate(lambda: ("pos|%d.00" % v) in p.r("coop_x_%d.txt" % v), "%s ve o jogador %d" % (p.nome, v))
        for pc in (p3, p4):
            ate(lambda: ("|nm|" + host_name + "|") in pc.r("coop_in.txt"), pc.nome + " recebe nome UTF-8 do host")
        for pc in (h, p2, p4):
            ate(lambda: ("|nm|" + guest_name + "|") in pc.r("coop_x_3.txt"), pc.nome + " recebe nome UTF-8 do jogador 3")
        m = p3.r("coop_in.txt"); assert "|ev|" not in m and "-2" not in m and "sp=" not in m and "vas=" not in m and "|own|host|" in m, m
        assert "|ev|99|duelo|" in p2.r("coop_in.txt"); print("ok    evento de duelo so chega ao jogador 2")
        def p2_de_novo(i): p2.w("coop_out.txt", hb(2 + i, "Dois", "host", 0, "|mx|500|falta|501|col|"))
        p2_de_novo(0.1)
        ate(lambda: "|mx|510|falta|501,502,503|col|400|" in h.r("coop_in.txt"), "host recebe os pedidos de todos juntos")
        # ---- mundo: snapshot do dono
        h.w("coop_snap_out.txt", "8|host|K|0|1|600:1:2:3:0:0:-1:0:0:0:0$")
        for p in (p2, p3, p4): ate(lambda: "8|host|K|" in p.r("coop_snap_in.txt"), p.nome + " recebe o mundo do host")
        # ---- cada aviso de batalha tem uma entrada propria no PC que manda no mundo
        p2.w("coop_snap_out.txt", "2|join|E|0|0|#602:1$")
        p3.w("coop_snap_out.txt", "3|join|E|0|0|#600:1$")
        p4.w("coop_snap_out.txt", "3|join|E|0|0|#601:1$")
        ate(lambda: "|2|join|E|0|0|#602:1$" in h.r("coop_snap_in.txt"), "host recebe o aviso do jogador 2")
        ate(lambda: "|3|join|E|0|0|#600:1$" in h.r("coop_x_event_3.txt") and
                    "|3|join|E|0|0|#601:1$" in h.r("coop_x_event_4.txt"),
            "host conserva os avisos simultaneos dos jogadores 3 e 4")
        # ---- o jogador 2 assume o mundo
        h.w("coop_out.txt", hb(1.5, "Host", "join", 7)); p2.w("coop_out.txt", hb(2.5, "Dois", "join", 7))
        p2.w("coop_snap_out.txt", "20|join|K|7|1|600:1:9:9:0:0:-1:0:0:0:0$")
        for p in (p3, p4):
            ate(lambda: re.search(r"^\d+\|20\|host\|K\|1\|", p.r("coop_snap_in.txt")), p.nome + " segue o novo dono")
            ate(lambda: "|own|host|1|" in p.r("coop_in.txt") and p.st("dono") == "2", p.nome + " sabe da troca")
        h.w("coop_snap_out.txt", "9|host|D|0|1|600:1:0:0:0:0:-1:0:0:0:0$"); time.sleep(0.6)
        assert "|9|host|D" not in p3.r("coop_snap_in.txt"); print("ok    snapshot do dono antigo ignorado")
        p3.w("coop_snap_out.txt", "4|join|E|0|0|#799:1$")
        h.w("coop_snap_out.txt", "4|host|E|7|0|#605:1$")
        p4.w("coop_snap_out.txt", "5|join|E|1|0|#604:1$")
        ate(lambda: "|4|host|E|7|0|#605:1$" in p2.r("coop_snap_in.txt"), "jogador 2 recebe o aviso do host")
        ate(lambda: "|5|host|E|7|0|#604:1$" in p2.r("coop_x_event_4.txt"), "jogador 2 recebe o aviso do jogador 4")
        assert p2.r("coop_x_event_3.txt") == "", "aviso da epoca antiga chegou ao novo dono"
        p3.w("coop_snap_out.txt", "5|join|E|1|0|#603:1$")
        ate(lambda: "|5|host|E|7|0|#603:1$" in p2.r("coop_x_event_3.txt") and
                    "|5|host|E|7|0|#604:1$" in p2.r("coop_x_event_4.txt"),
            "jogador 2 conserva os avisos dos jogadores 3 e 4")
        owner_inputs = [(h, "coop_snap_in.txt"), (p2, "coop_snap_in.txt"), (p2, "coop_x_event_3.txt")]
        before = [pc.r(name) for pc, name in owner_inputs]
        p3.w("coop_snap_out.txt", "4|join|K|9|1|600:1:5:5:0:0:-1:0:0:0:0$")
        time.sleep(0.5)
        assert [pc.r(name) for pc, name in owner_inputs] == before
        print("ok    jogador 3 nao consegue mandar o mundo")
        # ---- saidas
        p3.fim(); ate(lambda: h.st("extras") == "1" and h.r("coop_x_3.txt") == "" and "pos|" not in p4.r("coop_x_3.txt") and "pos|" not in p2.r("coop_x_3.txt"), "jogador 3 caiu: some para todos")
        assert p2.st("state") == "connected" and p4.st("state") == "connected"; print("ok    os outros continuam")
        v = novo("velho", versao="v136"); entra(v); ate(lambda: v.st("detail") == "diff_version", "versao diferente recusada"); v.fim()
        h.w("coop_out.txt", "fim|teste")
        ate(lambda: "|fim|teste" in p2.r("coop_in.txt"), "fim do mundo chegou ao jogador 2")
        for pc in (h, p2):
            assert all(not pc.r("coop_x_event_%d.txt" % pid) for pid in (3, 4)), pc.nome
        p2.cmd("stop"); ate(lambda: p4.st("detail") == "p2_left" and h.st("extras") == "0", "jogador 2 saiu: o 4 e avisado")
        for pc in (h, p2):
            assert all(not pc.r("coop_x_event_%d.txt" % pid) for pid in (3, 4)), pc.nome
        entra(p4); ate(lambda: p4.st("state") == "connected" and h.st("peer") == "1" and p4.st("pid") == "2", "o 4 volta como jogador 2")
        for p in pcs:
            e = open(os.path.join(base, p.nome, "err.txt")).read(); assert "Traceback" not in e, p.nome + e
        print("TODOS OS TESTES PASSARAM")
    except AssertionError:
        for p in pcs: print("==", p.nome, open(os.path.join(base, p.nome, "err.txt")).read()[-1500:], open(os.path.join(p.tools, "coop_helper_log.txt")).read()[-1200:])
        raise
    finally:
        for p in pcs: p.fim()
        shutil.rmtree(base, ignore_errors=True)
main()

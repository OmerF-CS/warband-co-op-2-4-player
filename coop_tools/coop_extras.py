# -*- coding: utf-8 -*-
# COOP 3-4 JOGADORES (EXPERIMENTAL) - jogadores 3 e 4 (Python 2.7)
#
# O jogo entre o host (1) e o jogador 2 continua IGUAL (coop_helper.py). Este arquivo so cuida de quem entra depois:
#   * recebe o mundo do host e as posicoes do mundo, como o jogador 2 recebe;
#   * NUNCA vira dono do mundo (so o host e o jogador 2 trocam esse posto);
#   * aparece no mapa dos outros (e ve os outros) como um grupo-imagem.
# Ligar: lua\coop_max_jogadores.txt no PC do HOST com 3 ou 4. Sem o arquivo = 2 = nada muda.
#
# Linhas novas na conexao (host -> cliente):  P|numero   W|quem e o dono do mundo (1/2)   X|numero|posicao   N|motivo
#                         (cliente -> host):  XOK|numero (so uma versao que conhece este modo responde)
#                         (host -> jogador 2): XE|numero|aviso E (quando o jogador 2 manda no mundo)
from __future__ import print_function
import base64
import os
import re
import select
import socket
import time

ESPERA_OK = 10.0            # s para o cliente responder XOK e mandar a versao
MAX_FILA = 1024 * 1024      # bytes na fila de um jogador lento: acima disso os snapshots parciais dele sao pulados
MAX_FILA_MORTE = 32 * 1024 * 1024
MAX_LINHA = 4 * 1024 * 1024
FILA_MUNDO = 256 * 1024
MOTIVOS = ("full", "diff_version", "p2_left", "host_closed")


def campo(msg, nome):
    """|nome|valor -> valor (None se nao ha)"""
    m = re.search(r"\|%s\|([^|]*)" % nome, msg)
    return m.group(1) if m else None


def ids(txt):
    return [int(x) for x in re.findall(r"\d+", txt or "")]


def posicao(msg):
    m = re.match(r"^pos\|(-?[\d.]+)\|(-?[\d.]+)\|(\d+)", msg)
    return m.groups() if m else None


def rk_limpo(rk):
    """Do resumo de reino do host, tira o que e pessoal entre ele e o jogador 2 (casamento, vassalagem, marechal)."""
    ok = ("n", "b", "k", "st", "fn", "r", "c", "g", "x", "cv", "l", "lx", "fa", "tp", "f0", "f1")
    return ";".join(p for p in rk.split(";") if p.split("=", 1)[0] in ok)


def msg_para_extra(msg, epoca, versao):
    """Mensagem do host como o jogador 3/4 deve ver: sem eventos, duelos, perseguicoes... que sao so do jogador 2."""
    if msg.startswith("fim|") or msg.startswith("start|"):
        return msg
    p = posicao(msg)
    if not p:
        return None
    out = "pos|%s|%s|%s" % p
    m = re.search(r"\|clk\|[^|]*\|[^|]*\|\w+", msg)
    if m:
        out += m.group(0)
    out += "|own|host|%d|%d|0" % (epoca, versao)
    for nome in ("ban", "rk", "nm", "tp", "mov", "pres", "mid"):
        v = campo(msg, nome)
        if v is not None:
            out += "|%s|%s" % (nome, rk_limpo(v) if nome == "rk" else v)
    est = campo(msg, "est")
    if est and re.match(r"^(cidade|cerco|batalha|dialogo|carregando|preso):", est) and "-2" not in est:
        out += "|est|" + est
    return out


def msg_imagem(msg):
    """So o necessario para desenhar um jogador no mapa de outro."""
    p = posicao(msg)
    if not p:
        return None
    out = "pos|%s|%s|%s" % p
    for nome in ("ban", "nm", "mid"):
        v = campo(msg, nome)
        if v is not None:
            out += "|%s|%s" % (nome, v)
    est = campo(msg, "est") or ""
    return out + "|oc|%d" % (1 if re.match(r"^(cidade|carregando|preso)", est) else 0)


class Extra(object):
    def __init__(self, sock, addr, pid):
        now = time.time()
        self.sock, self.addr, self.pid = sock, addr, pid
        self.buf, self.fila = "", ""
        self.t0 = self.recv_t = self.sent_t = now
        self.xok, self.versao, self.modulo, self.pronto = False, None, None, False
        self.tx, self.sent_sig, self.taken = None, None, False
        self.msg, self.msg_t = None, 0.0
        self.fechar_em = None

    def por(self, linha):
        # O socket e a fila usam bytes; os textos do jogo chegam em UTF-8.
        if isinstance(linha, unicode):
            linha = linha.encode("utf-8")
        self.fila += linha + "\n"


class Extras(object):
    def __init__(self, helper, write_text, read_text, log, chunk, timeout, preparar_mundo):
        self.h, self.write_text, self.read_text, self.log = helper, write_text, read_text, log
        self.chunk, self.timeout, self.preparar_mundo = chunk, timeout, preparar_mundo
        self.c = {}                      # numero (3, 4) -> Extra
        self.recusados = []              # conexoes que so esperam o aviso sair
        self.pid, self.dono_cli = 0, 1   # neste PC, quando ele e cliente
        self.zerar_dono()
        self.msg_host, self.msg_p2 = None, None
        self.x_ult = {}
        self.limpar_arquivos()

    # ------------------------------------------------------------ configuracao / arquivos
    def maximo(self):
        """2 (padrao), 3 ou 4 jogadores"""
        m = re.search(r"\d+", self.read_text(os.path.join(self.h.lua_dir, "coop_max_jogadores.txt")) or "")
        return max(2, min(4, int(m.group(0)))) if m else 2

    def arq(self, pid):
        return os.path.join(self.h.lua_dir, "coop_x_%d.txt" % pid)

    def limpar_arquivos(self):
        for pid in (2, 3, 4):
            if os.path.exists(self.arq(pid)):
                self.write_text(self.arq(pid), "")

    def gravar_imagem(self, pid, txt):
        self.x_ult[pid] = self.x_ult.get(pid, 0) + 1
        self.write_text(self.arq(pid), "%d|%s\r\n" % (self.x_ult[pid], txt) if txt else "")

    def extra_event_path(self, pid):
        return os.path.join(self.h.lua_dir, "coop_x_event_%d.txt" % pid)

    def write_extra_event(self, pid, snapshot):
        self.h.snap_seq += 1
        self.write_text(self.extra_event_path(pid), "%d|%s\r\n" % (self.h.snap_seq, snapshot))

    def clear_extra_events(self):
        for pid in (3, 4):
            path = self.extra_event_path(pid)
            if os.path.exists(path):
                self.write_text(path, "")

    def status(self):
        eu = 1 if self.h.mode == "host" else (self.pid or 2)
        return "pid=%d\r\ndono=%d\r\nextras=%d\r\n" % (eu, self.dono_cli if self.h.mode == "join" else self.dono,
                                                         len([1 for e in self.c.values() if e.pronto]))

    # ------------------------------------------------------------ CLIENTE
    def cliente_zerar(self):
        self.pid, self.dono_cli = 0, 1
        self.limpar_arquivos()

    def cliente_linha(self, line):
        """True = era uma linha deste modo"""
        t, _, r = line.partition("|")
        if t == "P" and r.isdigit():
            self.pid = int(r)
            self.log("sou o jogador %d" % self.pid)
            self.h.send_line("XOK|%d" % self.pid)
            self.h.write_status(force=True)
        elif t == "W" and r in ("1", "2"):
            self.dono_cli = int(r)
            self.h.write_status(force=True)
        elif t == "X":
            pid, _, txt = r.partition("|")
            if pid in ("2", "3", "4") and int(pid) != self.pid:
                self.gravar_imagem(int(pid), txt)
        elif t == "XE":
            pid, _, snapshot = r.partition("|")
            if self.pid in (0, 2) and pid in ("3", "4"):
                self.write_extra_event(int(pid), snapshot)
        elif t == "N":
            self.h.drop("o host recusou: %s" % r, r if r in MOTIVOS else "lost")
        else:
            return False
        return True

    # ------------------------------------------------------------ HOST: dono do mundo
    def zerar_dono(self):
        self.dono, self.ep_real, self.dono_t = 1, 0, 0.0    # quem manda o mundo (1 ou 2) e a epoca dele
        self.ep_x, self.versao = 0, 0                       # epoca que os extras veem: so sobe
        self.clear_extra_events()

    def conferir_dono(self, src, epoca):
        now = time.time()
        if src != self.dono or epoca != self.ep_real:
            if not (epoca > self.ep_real or src == self.dono or now - self.dono_t > 5.0):
                return False                                # quem perdeu o posto ainda mandando
            self.dono, self.ep_real, self.versao = src, epoca, 0
            self.ep_x += 1
            self.log("jogadores 3/4: o dono do mundo agora e o jogador %d (epoca %d)" % (src, epoca))
            for e in self.prontos():
                e.por("W|%d" % src)
                self.mandar_host(e)                         # a epoca nova tem que chegar antes do snapshot
        self.dono_t = now
        return True

    def prontos(self):
        return [e for _, e in sorted(self.c.items()) if e.pronto]

    def de_snapshot(self, src, txt):
        """snapshot do host (1) ou do jogador 2: vai para os extras se for do dono do mundo"""
        p = txt.split("|", 5)
        if len(p) < 6 or p[2] not in ("K", "Q", "D") or not p[0].isdigit() or not p[3].isdigit():
            return
        if not self.conferir_dono(src, int(p[3])):
            return
        self.versao = int(p[0])
        linha = None
        for e in self.prontos():
            if p[2] == "D" and len(e.fila) > MAX_FILA:
                continue                                    # atrasado: o proximo completo acerta tudo
            linha = linha or "S|%s|host|%s|%d|%s|%s" % (p[0], p[2], self.ep_x, p[4], p[5])
            e.por(linha)

    def mandar_host(self, e):
        m = self.msg_host and msg_para_extra(self.msg_host, self.ep_x, self.versao)
        if m:
            e.por("M|" + m)

    def espalhar_imagem(self, pid, img):
        for e in self.prontos():
            if e.pid != pid:
                e.por("X|%d|%s" % (pid, img))

    def de_msg(self, src, msg):
        """mensagem do host (1) ou do jogador 2"""
        if src == 1:
            self.msg_host = msg
            for e in self.prontos():
                self.mandar_host(e)
            if msg.startswith("fim|"):
                self.zerar_dono()
        else:
            self.msg_p2 = msg
            img = msg_imagem(msg)
            if img:
                self.espalhar_imagem(2, img)

    def pedidos(self, msg, destino):
        """Quem recebe e o dono do mundo: junta ao que o outro pediu os grupos que faltam nos extras."""
        if destino != self.dono or not msg.startswith("pos|"):
            return msg
        now = time.time()
        L = [e.msg for e in self.prontos() if e.msg and now - e.msg_t < 10.0]
        if not L:
            return msg
        for nome, lim in (("mx", 1), ("falta", 80), ("col", 12)):
            v = ids(campo(msg, nome))
            for m in L:
                v += ids(campo(m, nome))
            v = [max(v)] if (nome == "mx" and v) else sorted(set(v))[:lim]
            novo = "|%s|%s" % (nome, ",".join(str(x) for x in v))
            if campo(msg, nome) is not None:
                msg = re.sub(r"\|%s\|[^|]*" % nome, lambda _: novo, msg, 1)
            elif v:
                msg += novo
        return msg

    # ------------------------------------------------------------ HOST: conexoes
    def aceitar(self):
        if self.h.listener is None or self.maximo() <= 2:
            return
        r, _, _ = select.select([self.h.listener], [], [], 0)
        if not r:
            return
        try:
            s, addr = self.h.listener.accept()
            s.setblocking(0)
        except Exception:
            return
        try:
            if s.recv(1, socket.MSG_PEEK) == "":            # desistiu enquanto esperava na fila
                s.close()
                return
        except Exception:
            pass                                            # nada para ler ainda: normal
        pid = next((n for n in range(3, self.maximo() + 1) if n not in self.c), None)
        e = Extra(s, addr[0], pid or 0)
        if pid is None:
            self.log("jogador recusado (cheio): %s" % addr[0])
            self.recusar(e, "full")
            return
        self.c[pid] = e
        e.por("P|%d" % pid)
        e.por("D|" + self.h.meu_modulo())
        e.por("V|" + self.h.minha_versao())
        self.log("jogador %d conectou: %s (esperando a versao dele)" % (pid, addr[0]))

    def recusar(self, e, motivo):
        e.por("N|" + motivo)
        e.fechar_em = time.time() + 3.0
        self.recusados.append(e)

    def refusal_pending(self, e, now):
        if now >= e.fechar_em or not self.enviar(e):
            return False
        # Fechar com D/V ainda por ler pode fazer o Winsock descartar o aviso N.
        try:
            return bool(e.sock.recv(65536))
        except socket.error as err:
            return getattr(err, "errno", None) in (11, 35, 10035)

    def tirar(self, e, por_que, motivo=None):
        self.log("jogador %d saiu: %s" % (e.pid, por_que))
        if self.c.get(e.pid) is e:
            del self.c[e.pid]
            self.gravar_imagem(e.pid, None)
            self.espalhar_imagem(e.pid, "")
            if self.h.sock is not None:
                self.h.send_line("X|%d|" % e.pid)
        if motivo:
            self.recusar(e, motivo)
        else:
            self.matar(e)

    @staticmethod
    def matar(e):
        try:
            e.sock.close()
        except Exception:
            pass

    def fechar(self, motivo):
        """o jogador 2 saiu ou o host parou: sem o par principal os extras ficariam num mundo parado"""
        for e in list(self.c.values()):
            self.log("jogador %d desconectado: %s" % (e.pid, motivo))
            self.gravar_imagem(e.pid, None)
            e.por("N|" + motivo)
            self.enviar(e)
            self.matar(e)
        self.c = {}
        for e in self.recusados:
            self.matar(e)
        self.recusados = []
        self.msg_p2 = None
        self.zerar_dono()

    def enviar(self, e):
        """manda o que der sem parar o auxiliar (um jogador lento nao atrasa os outros). False = conexao caiu"""
        try:
            while e.fila:
                n = e.sock.send(e.fila[:65536])
                e.fila = e.fila[n:]
                e.sent_t = time.time()
        except Exception as x:
            if getattr(x, "errno", None) in (11, 35, 10035):    # cheio agora: continua na proxima volta
                return True
            return False
        return True

    def ler(self, e):
        try:
            data = e.sock.recv(65536)
        except Exception as x:
            return getattr(x, "errno", None) in (11, 35, 10035)
        if not data:
            return False
        e.recv_t = time.time()
        e.buf += data
        while "\n" in e.buf:
            line, e.buf = e.buf.split("\n", 1)
            self.linha(e, line.strip())
        return len(e.buf) < MAX_LINHA

    def linha(self, e, line):
        t, _, r = line.partition("|")
        if t == "XOK":
            e.xok = r == str(e.pid)
        elif t == "V":
            e.versao = r.strip()
        elif t == "D":
            e.modulo = r.strip()
        elif t == "T":
            e.taken, e.tx = True, None
            self.log("jogador %d ja carregou o mundo" % e.pid)
        elif t == "M" and e.pronto:
            e.msg, e.msg_t = r, time.time()
            img = msg_imagem(r)
            if img:
                self.gravar_imagem(e.pid, img)
                self.espalhar_imagem(e.pid, img)
                if self.h.sock is not None:
                    self.h.send_line("X|%d|%s" % (e.pid, img))
        elif t == "S" and e.pronto:
            self.destruidos(e.pid, r)

    def destruidos(self, pid, txt):
        """Traduz a epoca do aviso E para a epoca do dono e conserva o remetente."""
        p = txt.split("|", 5)
        if len(p) < 6 or p[2] != "E" or p[3] != str(self.ep_x):
            return
        snapshot = "%s|%s|E|%d|%s|%s" % (p[0], "join" if self.dono == 1 else "host", self.ep_real, p[4], p[5])
        if self.dono == 1:
            self.write_extra_event(pid, snapshot)
        elif self.h.sock is not None:
            self.h.send_line("XE|%d|%s" % (pid, snapshot))

    def conferir_entrada(self, e):
        """mesma versao e mesmo modulo: so assim o mundo vai para ele"""
        if e.pronto:
            return True
        if e.xok and e.versao is not None and e.modulo is not None:
            nome = lambda m: re.sub(r"_teste2$", "", m.strip().lower())
            if e.versao != self.h.minha_versao() or nome(e.modulo) != nome(self.h.meu_modulo()):
                self.tirar(e, "versao/modulo diferente (%s, %s)" % (e.versao, e.modulo), "diff_version")
                return False
            e.pronto = True
            self.log("jogador %d pronto" % e.pid)
            e.por("W|%d" % self.dono)
            self.mandar_host(e)
            if self.msg_p2 and msg_imagem(self.msg_p2):
                e.por("X|2|" + msg_imagem(self.msg_p2))
            return True
        if time.time() - e.t0 > ESPERA_OK:
            self.tirar(e, "versao antiga do mod (nao conhece 3-4 jogadores)", "diff_version")
            return False
        return True

    def mundo(self, e):
        h = self.h
        if not e.pronto or e.taken:
            return
        if e.tx is None:
            sig = h.newest_sig
            if sig is None or sig == e.sent_sig or time.time() - sig[2] < 1.5 or not h.host_mundo_pronto(sig[2]):
                return
            tipo, dados = self.preparar_mundo(os.path.join(h.save_dir, sig[0]), sig[1])
            if dados is None:
                return
            e.sent_sig = sig
            e.tx = {"d": dados, "i": 0, "n": max(1, (len(dados) + self.chunk - 1) // self.chunk), "t": tipo}
            self.log("enviando o mundo ao jogador %d (%s, %d bytes)" % (e.pid, sig[0], len(dados)))
        while e.tx is not None and len(e.fila) < FILA_MUNDO:
            i = e.tx["i"]
            e.por("%s|%d|%d|%s" % (e.tx["t"], i, e.tx["n"],
                                   base64.b64encode(e.tx["d"][i * self.chunk:(i + 1) * self.chunk])))
            e.tx["i"] = i + 1
            if i + 1 >= e.tx["n"]:
                e.tx = None

    def tick(self):
        """host com o jogador 2 conectado: chamado a cada volta do auxiliar"""
        self.aceitar()
        now = time.time()
        for e in list(self.recusados):
            if not self.refusal_pending(e, now):
                self.recusados.remove(e)
                self.matar(e)
        for e in list(self.c.values()):
            r, _, _ = select.select([e.sock], [], [], 0)
            if r and not self.ler(e):
                self.tirar(e, "o outro lado fechou")
                continue
            if self.c.get(e.pid) is not e or not self.conferir_entrada(e):
                continue
            self.mundo(e)
            if now - e.sent_t > 1.0 and not e.fila:
                e.por("H")
            if not self.enviar(e):
                self.tirar(e, "erro ao enviar")
            elif len(e.fila) > MAX_FILA_MORTE:
                self.tirar(e, "conexao lenta demais")
            elif now - e.recv_t > self.timeout:
                self.tirar(e, "sem resposta")

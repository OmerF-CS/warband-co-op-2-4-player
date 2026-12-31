# -*- coding: utf-8 -*-
# COOP - programa auxiliar de rede (Python 2.7)
#
# Fica aberto ao lado do jogo. Obedece os comandos que o jogo escreve em
# coop_cmd.txt (host / join / stop) e copia mensagens entre os arquivos do
# jogo (pasta lua) e o outro PC, via TCP.
#
#   python coop_helper.py --luadir ..\lua
#
# Cliente (PC2): o mundo recebido do host fica em sg08.sav. Ele e APAGADO assim que o jogo termina de
# carrega-lo (comando "loaded" do Lua) e, por garantia, tambem quando o PC2 desconecta, volta ao menu
# principal ou fecha o jogo (veja request_purge / check_game). Depois de carregado, o cliente nao
# aceita outro mundo e o host para de reenviar: o proximo mundo so vem numa nova conexao.
# So apaga o que este programa mesmo gravou (marcado em coop_mundo_recebido.txt), entao nunca
# toca nos saves normais (sg00 ...) nem no mundo do host.
from __future__ import print_function
import argparse
import base64
import os
import re
import select
import socket
import struct
import subprocess
import sys
import time
import zlib

from coop_extras import Extras   # 3-4 jogadores (experimental)

TICK = 0.05
CHUNK = 65536                 # bytes do save por mensagem (v78: 64 KB, compactados)
WORLD_NAME = "sg08.sav"         # o jogo so lista saves sg00..sg08: o mundo do host usa o ULTIMO slot
HEARTBEAT = 1.0
TIMEOUT = 15.0    # v120m: era 6 s; um PC pesado (2 jogos, salvando) parava mais que isso e a conexao caia a toa
STATUS_EVERY = 1.0
MARKER_NAME = "coop_mundo_recebido.txt"   # existe so enquanto ha um mundo recebido do host nesta pasta de saves
GAME_HINT = "warband"                     # parte do nome do .exe do jogo (mb_warband.exe, mb_warband_wse2.exe)
GAME_CHECK_EVERY = 3.0
PURGE_RETRY = 1.0


LOG_ARQ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "coop_helper_log.txt")   # v75
MUTEX = [None]                                   # v89f: mutex de instancia unica (solto ao relancar)
ARGS = [None]                                    # v89f: argumentos da linha de comando (para relancar)
try:
    if not os.environ.get("COOP_HELPER_CONTINUA"):   # v89f: relancado: continua o mesmo log
        open(LOG_ARQ, "w").close()               # cada execucao do auxiliar comeca o arquivo do zero
except Exception:
    LOG_ARQ = None


def log(msg):
    linha = "[%s] %s" % (time.strftime("%H:%M:%S"), msg)
    try:                                         # v89: aberto pelo coop_launcher com pythonw.exe nao ha console
        print(linha)
        sys.stdout.flush()
    except Exception:
        pass
    if LOG_ARQ:                                  # v75: tambem em coop_tools\coop_helper_log.txt (para conferir depois)
        try:
            with open(LOG_ARQ, "a") as f:
                f.write((linha.encode("latin-1", "replace") if isinstance(linha, unicode) else linha) + "\n")
        except Exception:
            pass


def idioma_do_mod(luadir):
    """v89c: "en", "pt" ou (v114) "tr" (lua\\coop_idioma.txt, gravado pelo coop_launcher; sem o arquivo, portugues)."""
    t = (read_text(os.path.join(luadir, "coop_idioma.txt")) or "").lower().replace("idioma", "")
    if "tr" in t:
        return "tr"
    return "en" if "en" in t else "pt"


def txt_idioma(luadir, pt, en, tr=None):
    """v114: o texto no idioma do mod (turco sem texto: ingles)"""
    i = idioma_do_mod(luadir)
    if i == "pt":
        return pt
    if i == "tr" and tr:
        return tr
    return en


def texto_arquivo(b):
    """v114: texto escrito pelo Lua (UTF-8 com o turco); arquivos antigos: latin-1"""
    if not isinstance(b, bytes):
        return b
    try:
        return b.decode("utf-8")
    except Exception:
        return b.decode("latin-1", "replace")


def documents_dir():
    """Pasta Documentos do Windows (funciona mesmo se estiver no OneDrive)."""
    try:
        import ctypes
        buf = ctypes.create_unicode_buffer(260)
        ctypes.windll.shell32.SHGetFolderPathW(None, 5, None, 0, buf)   # CSIDL_PERSONAL
        if buf.value:
            return buf.value
    except Exception:
        pass
    return os.path.join(os.path.expanduser("~"), "Documents")


def modulo_do_jogo():
    """v89e: o modulo que o jogo aberto esta usando (--module da linha de comando). Pela Oficina o launcher do WSE2
    tambem oferece "Warband Coop (Steam Workshop)": os saves desse ficam em ...\\Warband Coop\\Savegames, e nao em
    ...\\warband_coop. None se nao der para saber."""
    teste = os.environ.get("COOP_TESTE_MODULO")      # v115: teste com 2 jogos no mesmo PC (cada auxiliar o seu)
    if teste:
        return teste
    try:
        ps = ("Get-CimInstance Win32_Process -Filter \"Name like 'mb_warband%'\" | "
              "Where-Object { $_.Name -notlike '*dedicated*' } | ForEach-Object { $_.CommandLine }")
        p = subprocess.Popen(["powershell", "-NoProfile", "-NonInteractive", "-Command", ps],
                             stdout=subprocess.PIPE, stderr=subprocess.PIPE, creationflags=0x08000000)
        out, _ = p.communicate()
        for linha in (out or "").splitlines():
            m = re.search(r"--module\s+(.+?)(?:\s+--\S|\s*$)", linha.strip())
            if m:
                return m.group(1).strip().strip('"')
    except Exception as e:
        log("nao consegui ler o modulo do jogo: %s" % (e,))
    return None


def caminho_real(p):
    """v89f: caminho de verdade (resolve juncoes, como Modules\\warband_coop -> pasta da Oficina)."""
    try:
        import ctypes
        from ctypes import wintypes
        k32 = ctypes.windll.kernel32
        k32.CreateFileW.restype = wintypes.HANDLE
        h = k32.CreateFileW(u"%s" % p, 0, 7, None, 3, 0x02000000, None)   # OPEN_EXISTING, BACKUP_SEMANTICS
        if h in (None, wintypes.HANDLE(-1).value):
            return os.path.normcase(os.path.abspath(p))
        try:
            buf = ctypes.create_unicode_buffer(1024)
            n = k32.GetFinalPathNameByHandleW(h, buf, 1024, 0)
            if n:
                r = buf.value
                if r.startswith(u"\\\\?\\"):
                    r = r[4:]
                return os.path.normcase(r)
        finally:
            k32.CloseHandle(h)
    except Exception:
        pass
    return os.path.normcase(os.path.abspath(p))


def lua_do_modulo(game_dir, modulo):
    """v89f: pasta lua do modulo que o jogo abriu. "X (Steam Workshop)" -> pasta da Oficina que tem este mod (a mais
    recente, se houver mais de uma); outro nome -> <jogo>\\Modules\\<nome>\\lua."""
    if re.search(r"\(Steam Workshop\)\s*$", modulo, re.I):
        base = os.path.join(os.path.dirname(os.path.dirname(game_dir)), "workshop", "content", "48700")
        achadas = []
        try:
            for d in os.listdir(base):
                ml = os.path.join(base, d, "lua", "main.lua")
                if os.path.exists(ml) and os.path.exists(os.path.join(base, d, "coop_tools", "coop_helper.py")):
                    achadas.append((os.path.getmtime(ml), os.path.join(base, d, "lua")))
        except (IOError, OSError):
            pass
        if achadas:
            achadas.sort()
            return achadas[-1][1]
        return None
    return os.path.join(game_dir, "Modules", modulo, "lua")


def find_save_dir(module_name, forced=None):
    """Acha a pasta de saves do mod: Documentos\\Mount&Blade Warband WSE2\\<modulo>\\Savegames."""
    if forced:
        return forced
    docs = documents_dir()
    for game_dir in ("Mount&Blade Warband WSE2", "Mount&Blade Warband"):
        base = os.path.join(docs, game_dir)
        if not os.path.isdir(base):
            continue
        for name in os.listdir(base):                       # o nome do modulo pode variar em maiusculas
            if name.lower() == module_name.lower():
                return os.path.join(base, name, "Savegames")
    return os.path.join(docs, "Mount&Blade Warband WSE2", module_name, "Savegames")


def read_text(path):
    try:
        with open(path, "rb") as f:
            return f.read()
    except (IOError, OSError):
        return None


def write_text(path, text):
    try:
        if isinstance(text, type(u"")):
            text = text.encode("utf-8")
        with open(path, "wb") as f:
            f.write(text)
    except (IOError, OSError) as e:
        log("erro ao escrever %s: %s" % (path, e))


def sem_atraso(s):
    """v97: TCP_NODELAY: mensagens pequenas saem na hora (sem isso o Windows junta e segura ate ~200 ms)."""
    try:
        s.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
    except Exception as e:
        log("nao consegui ligar o TCP_NODELAY: %s" % (e,))


def game_running(hint):
    """True/False se existe um processo cujo nome contem 'hint'; None se nao deu para saber."""
    try:
        flags = 0x08000000 if os.name == "nt" else 0        # CREATE_NO_WINDOW
        p = subprocess.Popen(["tasklist", "/FO", "CSV", "/NH"], stdout=subprocess.PIPE,
                             stderr=subprocess.PIPE, creationflags=flags)
        out, _ = p.communicate()
        if p.returncode != 0:
            return None
        if not isinstance(out, str):
            out = out.decode("mbcs", "replace")
        hint = hint.lower()
        for line in out.splitlines():
            if line.startswith('"'):
                nome = line.split('"')[1].lower()
                if hint in nome:
                    return True
        return False
    except Exception:
        return None


# ---------------------------------------------------------------- v66: clique automatico em "Carregar Jogo"
# O WSE2 nao tem operacao para carregar um save; entao, voltando da batalha entre jogadores, o auxiliar clica
# sozinho no botao nativo "Carregar Jogo", no slot certo e em "Carregar". Posicoes do game_variables.txt
# (interface: x 0..1 da esquerda, y 0..0.75 de baixo). So clica com a janela do jogo NA FRENTE; senao desiste.
# v75: a tela de saves demora para abrir (le os saves): com 2 s o clique no slot caia antes dela e o jogo ficava
# parado na tela de saves. Agora espera 4 s e repete slot + Carregar 3 vezes; para sozinho quando o mundo abre
# (o jogo tira a tela preta: coop_cobrir.txt = 0).
AUTO_PASSOS = (
    # (espera antes, o que fazer)
    (0.3, "frente"),
    (0.2, "botao_carregar"),
) + ((5.0, "slot"), (0.6, "slot_duplo"), (1.5, "done")) + ((3.0, "slot"), (0.6, "slot_duplo"), (1.5, "done")) * 5
# v77: no teste das 20:48 so carregou na 2a rodada (a tela de saves demora na 1a vez): 6 rodadas, ~32 s no total
# v68: depois da batalha o jogo cai na tela do multiplayer (Selecionar perfil / Multiplayer); "Anterior" volta ao
# menu principal (que abre o lobby sozinho). Medido na tela: x 78% da largura, 89% da altura (de cima).
# v72: o jogo as vezes demora (troca o tamanho da janela) e 2 cliques nao bastavam: o PC1 ficava preso na tela
# preta. Agora clica de novo a cada 2,5 s (ate ~40 s) enquanto o jogo nao chegou ao menu principal; cada clique
# reacha a janela e mede o tamanho dela de novo. O botao Anterior ficou maior (game_variables.txt).
PASSOS_VOLTAR = ((0.3, "frente"), (1.5, "anterior")) + tuple((2.5, "anterior") for _ in range(16))   # v78: 1o clique mais cedo
UI_ANTERIOR = (0.79, 0.082)
UI_CARREGAR_JOGO = (0.05 + 0.185 / 2, 0.44 + 0.031 / 2)   # initial_resume_game_button
UI_DONE = (0.76, 0.055)                                    # save_b_done (0.70, 0.03, altura 0.05)
# v90: botao "Multiplayer" do jogo, INVISIVEL (sem texto) num canto vazio do menu principal (game_variables.txt,
# initial_multiplayer_button: 0.05, 0.10, 0.185 x 0.031): o auxiliar abre a tela de perfis quando nao ha perfil
UI_MULTIPLAYER = (0.05 + 0.185 / 2, 0.10 + 0.031 / 2)
PASSOS_MP = ((0.8, "frente"), (0.6, "multiplayer"))


def perfis_multiplayer():
    """v90: quantos perfis de multiplayer existem (%APPDATA%\\Mount&Blade Warband WSE2\\profiles.dat: o numero na
    posicao 8). 0 sem arquivo; None se nao deu para ler."""
    try:
        arq = os.path.join(os.environ.get("APPDATA", ""), "Mount&Blade Warband WSE2", "profiles.dat")
        if not os.path.exists(arq):
            return 0
        with open(arq, "rb") as f:
            b = f.read(12)
        if len(b) < 12:
            return 0
        import struct
        return struct.unpack("<i", b[8:12])[0]
    except Exception:
        return None


def ui_slot(i):
    """Centro do slot i (sg00..sg08) na grade 3 x 3 da tela de carregar (save_b_save_x/y, _x_a/_y_a)."""
    col, lin = i % 3, i // 3
    return (0.015 + 0.32 * col + 0.15, 0.51 - 0.21 * lin + 0.10)


class AutoClique(object):
    def __init__(self):
        self.ativo = False
        self.ok_ctypes = False
        try:
            import ctypes
            from ctypes import wintypes
            self.ct, self.wt = ctypes, wintypes
            self.u32 = ctypes.windll.user32
            self.k32 = ctypes.windll.kernel32
            try:
                self.u32.SetProcessDPIAware()
            except Exception:
                pass
            self.ok_ctypes = True
        except Exception as e:
            log("clique automatico indisponivel: %s" % e)

    def comecar(self, slot, continuar=None):
        if not self.ok_ctypes:
            return
        self.ativo, self.slot, self.passo, self.t = True, slot, 0, time.time()
        self.passos, self.continuar = AUTO_PASSOS, continuar
        self.hwnd = None
        log("clique automatico: vou carregar o slot sg%02d" % slot)

    def comecar_voltar(self, continuar):
        """v68: clica em Anterior na tela do multiplayer. continuar() = False cancela (ja chegou ao menu)."""
        if not self.ok_ctypes:
            return
        self.ativo, self.slot, self.passo, self.t = True, 0, 0, time.time()
        self.passos, self.continuar = PASSOS_VOLTAR, continuar
        self.hwnd = None
        log("clique automatico: vou clicar em Anterior (tela do multiplayer -> menu principal)")

    def comecar_mp(self):
        """v90: clica no botao Multiplayer (invisivel) do menu principal: abre a tela de perfis."""
        if not self.ok_ctypes:
            return
        self.ativo, self.slot, self.passo, self.t = True, 0, 0, time.time()
        self.passos, self.continuar = PASSOS_MP, None
        self.hwnd = None
        log("clique automatico: vou abrir a tela do multiplayer (nao ha perfil)")

    def nome_processo(self, pid):
        ct = self.ct
        h = self.k32.OpenProcess(0x1000, False, pid)            # PROCESS_QUERY_LIMITED_INFORMATION
        if not h:
            return ""
        try:
            buf = ct.create_unicode_buffer(520)
            n = self.wt.DWORD(520)
            if self.k32.QueryFullProcessImageNameW(h, 0, buf, ct.byref(n)):
                return os.path.basename(buf.value).lower()
            return ""
        finally:
            self.k32.CloseHandle(h)

    def achar_janela(self):
        ct, wt, u32 = self.ct, self.wt, self.u32
        achadas = []

        def cb(hwnd, _):
            if u32.IsWindowVisible(hwnd):
                pid = wt.DWORD()
                u32.GetWindowThreadProcessId(hwnd, ct.byref(pid))
                nome = self.nome_processo(pid.value)
                if nome.startswith("mb_warband") and "dedicated" not in nome:
                    r = wt.RECT()
                    u32.GetClientRect(hwnd, ct.byref(r))
                    if r.right > 200 and r.bottom > 150:
                        achadas.append((r.right * r.bottom, hwnd))
            return True

        PROTO = ct.WINFUNCTYPE(wt.BOOL, wt.HWND, wt.LPARAM)
        u32.EnumWindows(PROTO(cb), 0)
        if not achadas:
            return None
        achadas.sort()
        return achadas[-1][1]

    def na_frente(self):
        if self.hwnd is None:
            return False
        fg = self.u32.GetForegroundWindow()
        return bool(fg) and int(fg) == int(self.hwnd)

    def trazer_frente(self):
        u32 = self.u32
        u32.keybd_event(0x12, 0, 0, 0)                            # ALT (libera o SetForegroundWindow)
        u32.keybd_event(0x12, 0, 2, 0)
        # v73: SW_RESTORE so se a janela estiver MINIMIZADA. Antes ele era usado sempre e tirava o jogo do modo
        # maximizado (a janela ia para 1024x788 na volta da batalha; em tela cheia pode bugar)
        if u32.IsIconic(self.hwnd):
            u32.ShowWindow(self.hwnd, 9)                          # SW_RESTORE
        u32.SetForegroundWindow(self.hwnd)

    def ponto(self, ux, uy):
        ct, wt, u32 = self.ct, self.wt, self.u32
        r = wt.RECT()
        u32.GetClientRect(self.hwnd, ct.byref(r))
        p = wt.POINT(0, 0)
        u32.ClientToScreen(self.hwnd, ct.byref(p))
        x = p.x + int(ux * r.right)
        y = p.y + int((1.0 - uy / 0.75) * r.bottom)
        return x, y

    cobertura = None                  # v73: a tela preta (bloqueia os cliques do jogador; os meus passam)

    def clicar(self, ux, uy, vezes=1):
        x, y = self.ponto(ux, uy)
        cob = AutoClique.cobertura
        if cob is not None:
            cob.passar(True)
            time.sleep(0.05)
        try:
            self.u32.SetCursorPos(x, y)
            time.sleep(0.05)
            for _ in range(vezes):
                self.u32.mouse_event(0x0002, 0, 0, 0, 0)          # botao esquerdo: desce
                time.sleep(0.04)
                self.u32.mouse_event(0x0004, 0, 0, 0, 0)          # sobe
                time.sleep(0.08)
        finally:
            if cob is not None:
                time.sleep(0.05)
                cob.passar(False)
                self.u32.SetCursorPos(x, y)       # v78: o cursor volta a ficar "em cima" da tela preta (escondido)
        return x, y

    def parar(self, por):
        log("clique automatico: %s" % por)
        self.ativo = False

    def tick(self):
        if not self.ativo:
            return
        espera, acao = self.passos[self.passo]
        if time.time() - self.t < espera:
            return
        if self.continuar is not None and not self.continuar():
            return self.parar("o jogo ja chegou ao menu principal; nao preciso clicar")
        try:
            if acao == "frente":
                self.hwnd = self.achar_janela()
                voltando = self.passos is PASSOS_VOLTAR          # v72: na volta da batalha nunca desiste aqui
                if self.hwnd is None and not voltando:
                    return self.parar("janela do jogo nao encontrada; clique em Carregar Jogo a mao")
                if self.hwnd is not None and not self.na_frente():
                    self.trazer_frente()
                    time.sleep(0.3)
                if not self.na_frente() and not voltando:
                    return self.parar("o jogo nao esta na frente; clique em Carregar Jogo a mao")
            elif acao == "anterior":
                # v72: reacha a janela (ela muda de tamanho na volta) e, se saiu da frente, traz de novo
                self.hwnd = self.achar_janela() or self.hwnd
                if self.hwnd is not None and not self.na_frente():
                    self.trazer_frente()
                    time.sleep(0.3)
                if self.hwnd is not None and self.na_frente():
                    log("clique automatico: Anterior em %d,%d" % self.clicar(*UI_ANTERIOR))
                else:
                    log("clique automatico: o jogo nao esta na frente; tento de novo")
            else:
                if not self.na_frente():
                    return self.parar("o jogo saiu da frente; parei (clique a mao)")
                if acao == "botao_carregar":
                    r = self.wt.RECT()
                    self.u32.GetClientRect(self.hwnd, self.ct.byref(r))
                    log("clique automatico: Carregar Jogo em %d,%d (janela %dx%d)" %
                        (self.clicar(*UI_CARREGAR_JOGO) + (r.right, r.bottom)))
                elif acao == "slot":
                    log("clique automatico: slot sg%02d em %d,%d" % ((self.slot,) + self.clicar(*ui_slot(self.slot))))
                elif acao == "slot_duplo":
                    self.clicar(*ui_slot(self.slot), vezes=2)
                elif acao == "done":
                    log("clique automatico: Carregar em %d,%d" % self.clicar(*UI_DONE))
                elif acao == "multiplayer":
                    log("clique automatico: Multiplayer em %d,%d" % self.clicar(*UI_MULTIPLAYER))
        except Exception as e:
            return self.parar("erro: %s" % e)
        self.passo += 1
        self.t = time.time()
        if self.passo >= len(self.passos):
            self.parar("feito")


# ---------------------------------------------------------------- v67: tela preta por cima do jogo
# O jogo nao consegue desenhar por cima das telas do proprio motor (lista de servidores, "conectando"). Enquanto o
# jogo pede (coop_cobrir.txt = 1), o auxiliar poe uma janela preta "Carregando batalha..." exatamente por cima da
# janela do jogo: sempre no topo, sem pegar o foco e deixando os cliques passarem. Funciona com o jogo em janela ou
# tela cheia sem bordas.
class Cobertura(object):
    TEXTO = u"Carregando batalha..."
    NOTA = u""                            # v88: aviso pequeno no canto inferior esquerdo ("1|texto|n:aviso")

    def __init__(self, achador):
        self.achador = achador            # funcao que devolve a janela do jogo (hwnd) ou None
        self.quer = False
        self.vivo = False
        try:
            import threading
            t = threading.Thread(target=self.laco)
            t.daemon = True
            t.start()
            self.vivo = True
        except Exception as e:
            log("tela preta indisponivel: %s" % e)

    def passar(self, sim):
        """v73: True = os cliques passam pela tela preta (clique do auxiliar); False = a tela segura os cliques."""
        h = getattr(self, "hwnd", None)
        if not h:
            return
        try:
            import ctypes
            ctypes.windll.user32.SetWindowLongW(h, -20, self.ex | (0x00000020 if sim else 0))   # GWL_EXSTYLE
        except Exception as e:
            log("tela preta: erro ao liberar o clique: %s" % e)

    def laco(self):
        try:
            self._laco()
        except Exception as e:
            log("tela preta: erro %s" % e)

    def _laco(self):
        import ctypes
        from ctypes import wintypes as wt
        u32, g32, k32 = ctypes.windll.user32, ctypes.windll.gdi32, ctypes.windll.kernel32
        LRESULT = ctypes.c_long
        WNDPROC = ctypes.WINFUNCTYPE(LRESULT, wt.HWND, wt.UINT, wt.WPARAM, wt.LPARAM)
        u32.DefWindowProcW.argtypes = [wt.HWND, wt.UINT, wt.WPARAM, wt.LPARAM]
        u32.DefWindowProcW.restype = LRESULT

        class PAINTSTRUCT(ctypes.Structure):
            _fields_ = [("hdc", wt.HDC), ("fErase", wt.BOOL), ("rcPaint", wt.RECT), ("fRestore", wt.BOOL),
                        ("fIncUpdate", wt.BOOL), ("rgbReserved", ctypes.c_byte * 32)]

        class WNDCLASSW(ctypes.Structure):
            _fields_ = [("style", wt.UINT), ("lpfnWndProc", WNDPROC), ("cbClsExtra", ctypes.c_int),
                        ("cbWndExtra", ctypes.c_int), ("hInstance", wt.HINSTANCE), ("hIcon", wt.HICON),
                        ("hCursor", wt.HANDLE), ("hbrBackground", wt.HBRUSH), ("lpszMenuName", wt.LPCWSTR),
                        ("lpszClassName", wt.LPCWSTR)]

        preto = g32.GetStockObject(4)                                  # BLACK_BRUSH
        fonte = g32.CreateFontW(-34, 0, 0, 0, 400, 0, 0, 0, 0, 0, 0, 4, 0, u"Georgia")
        fonte_nota = g32.CreateFontW(-22, 0, 0, 0, 400, 0, 0, 0, 0, 0, 0, 4, 0, u"Georgia")

        def proc(hwnd, msg, wp, lp):
            if msg == 0x000F:                                          # WM_PAINT
                ps = PAINTSTRUCT()
                hdc = u32.BeginPaint(hwnd, ctypes.byref(ps))
                r = wt.RECT()
                u32.GetClientRect(hwnd, ctypes.byref(r))
                u32.FillRect(hdc, ctypes.byref(r), preto)
                g32.SetBkMode(hdc, 1)                                  # TRANSPARENT
                g32.SetTextColor(hdc, 0xFFFFFF)
                velha = g32.SelectObject(hdc, fonte)
                u32.DrawTextW(hdc, self.TEXTO, -1, ctypes.byref(r), 0x1 | 0x4 | 0x20)   # centro, meio, 1 linha
                if self.NOTA:                                          # v88: aviso no canto inferior esquerdo
                    g32.SelectObject(hdc, fonte_nota)
                    g32.SetTextColor(hdc, 0xBBBBBB)
                    rn = wt.RECT(r.left + 30, r.top, r.right - 30, r.bottom - 30)
                    u32.DrawTextW(hdc, self.NOTA, -1, ctypes.byref(rn), 0x0 | 0x8 | 0x20)   # esquerda, embaixo, 1 linha
                g32.SelectObject(hdc, velha)
                u32.EndPaint(hwnd, ctypes.byref(ps))
                return 0
            if msg == 0x0021:                                          # WM_MOUSEACTIVATE: nunca ativar
                return 3                                               # MA_NOACTIVATE
            if msg == 0x0020:                                          # v78: WM_SETCURSOR: sem cursor na tela preta
                u32.SetCursor(None)
                return 1
            return u32.DefWindowProcW(hwnd, msg, wp, lp)

        self._proc = WNDPROC(proc)                                     # guardar a referencia (senao o GC solta)
        hinst = k32.GetModuleHandleW(None)
        wc = WNDCLASSW()
        wc.lpfnWndProc = self._proc
        wc.hInstance = hinst
        wc.hbrBackground = preto
        wc.lpszClassName = u"CoopTelaPreta"
        u32.RegisterClassW(ctypes.byref(wc))
        # TOPMOST | TOOLWINDOW (fora da barra de tarefas) | NOACTIVATE | LAYERED. v73: sem TRANSPARENT: a tela
        # preta segura os cliques do jogador (nao ativa nem passa para o jogo); so os cliques do auxiliar passam,
        # porque ele liga o TRANSPARENT por um instante (passar)
        ex = 0x00000008 | 0x00000080 | 0x08000000 | 0x00080000
        self.ex = ex
        u32.CreateWindowExW.restype = wt.HWND
        u32.CreateWindowExW.argtypes = [wt.DWORD, wt.LPCWSTR, wt.LPCWSTR, wt.DWORD, ctypes.c_int, ctypes.c_int,
                                        ctypes.c_int, ctypes.c_int, wt.HWND, wt.HMENU, wt.HINSTANCE, wt.LPVOID]
        hwnd = u32.CreateWindowExW(ex, u"CoopTelaPreta", u"Carregando batalha", 0x80000000,   # WS_POPUP
                                   0, 0, 100, 100, None, None, hinst, None)
        if not hwnd:
            log("tela preta: nao consegui criar a janela")
            return
        u32.SetLayeredWindowAttributes(hwnd, 0, 255, 0x2)              # LWA_ALPHA (opaca)
        self.hwnd = hwnd
        msg = wt.MSG()
        mostrando, ultimo = False, None
        while True:
            while u32.PeekMessageW(ctypes.byref(msg), None, 0, 0, 1):  # PM_REMOVE
                u32.TranslateMessage(ctypes.byref(msg))
                u32.DispatchMessageW(ctypes.byref(msg))
            jogo = self.achador() if self.quer else None
            if jogo:
                r = wt.RECT()
                u32.GetClientRect(jogo, ctypes.byref(r))
                p = wt.POINT(0, 0)
                u32.ClientToScreen(jogo, ctypes.byref(p))
                ret = (p.x, p.y, r.right, r.bottom)
                if mostrando and ret == ultimo and getattr(self, "_txt_pintado", None) != (self.TEXTO, self.NOTA):
                    u32.InvalidateRect(hwnd, None, True)               # o texto (ou o aviso) mudou
                    self._txt_pintado = (self.TEXTO, self.NOTA)
                if not mostrando or ret != ultimo:
                    self._txt_pintado = (self.TEXTO, self.NOTA)
                    # HWND_TOPMOST, SWP_NOACTIVATE | SWP_SHOWWINDOW
                    u32.SetWindowPos(hwnd, -1, ret[0], ret[1], ret[2], ret[3], 0x0010 | 0x0040)
                    u32.InvalidateRect(hwnd, None, True)
                    if not mostrando:
                        log("tela preta: ligada por cima do jogo")
                    mostrando, ultimo = True, ret
            elif mostrando:
                u32.ShowWindow(hwnd, 0)                                # SW_HIDE
                mostrando, ultimo = False, None
                log("tela preta: desligada")
            time.sleep(0.03)


# ---------------------------------------------------------------- v90: aviso por cima do jogo (faixa no alto)
# Usado na tela de perfis do multiplayer (o jogo nao desenha nada do mod nas telas do proprio motor). Faixa escura com
# texto dourado no alto da janela do jogo; os cliques PASSAM por ela (WS_EX_TRANSPARENT).
class Aviso(object):
    def __init__(self, achador):
        self.achador = achador
        self.texto = u""
        self.quer = False
        try:
            import threading
            t = threading.Thread(target=self.laco)
            t.daemon = True
            t.start()
        except Exception as e:
            log("aviso indisponivel: %s" % e)

    def mostrar(self, texto):
        self.texto = texto
        self.quer = True

    def esconder(self):
        self.quer = False

    def altura(self, u32, g32, wt, hwnd, fonte, texto, larg):
        """v135: altura em pixels do texto quebrado em linhas de 'larg' pixels"""
        import ctypes
        r = wt.RECT(0, 0, max(100, larg), 0)
        hdc = u32.GetDC(hwnd)
        velha = g32.SelectObject(hdc, fonte)
        u32.DrawTextW(hdc, texto, -1, ctypes.byref(r), 0x1 | 0x10 | 0x400 | 0x800)      # DT_CALCRECT
        g32.SelectObject(hdc, velha)
        u32.ReleaseDC(hwnd, hdc)
        return r.bottom

    def laco(self):
        try:
            self._laco()
        except Exception as e:
            log("aviso: erro %s" % e)

    def _laco(self):
        import ctypes
        from ctypes import wintypes as wt
        u32, g32, k32 = ctypes.windll.user32, ctypes.windll.gdi32, ctypes.windll.kernel32
        LRESULT = ctypes.c_long
        WNDPROC = ctypes.WINFUNCTYPE(LRESULT, wt.HWND, wt.UINT, wt.WPARAM, wt.LPARAM)
        u32.DefWindowProcW.argtypes = [wt.HWND, wt.UINT, wt.WPARAM, wt.LPARAM]
        u32.DefWindowProcW.restype = LRESULT

        class PAINTSTRUCT(ctypes.Structure):
            _fields_ = [("hdc", wt.HDC), ("fErase", wt.BOOL), ("rcPaint", wt.RECT), ("fRestore", wt.BOOL),
                        ("fIncUpdate", wt.BOOL), ("rgbReserved", ctypes.c_byte * 32)]

        class WNDCLASSW(ctypes.Structure):
            _fields_ = [("style", wt.UINT), ("lpfnWndProc", WNDPROC), ("cbClsExtra", ctypes.c_int),
                        ("cbWndExtra", ctypes.c_int), ("hInstance", wt.HINSTANCE), ("hIcon", wt.HICON),
                        ("hCursor", wt.HANDLE), ("hbrBackground", wt.HBRUSH), ("lpszMenuName", wt.LPCWSTR),
                        ("lpszClassName", wt.LPCWSTR)]

        fundo = g32.CreateSolidBrush(0x0C161E)                         # castanho escuro (BGR)
        borda = g32.CreateSolidBrush(0x4A7E96)                         # bronze (BGR)
        fonte = g32.CreateFontW(-26, 0, 0, 0, 600, 0, 0, 0, 0, 0, 0, 4, 0, u"Georgia")

        def proc(hwnd, msg, wp, lp):
            if msg == 0x000F:                                          # WM_PAINT
                ps = PAINTSTRUCT()
                hdc = u32.BeginPaint(hwnd, ctypes.byref(ps))
                r = wt.RECT()
                u32.GetClientRect(hwnd, ctypes.byref(r))
                u32.FillRect(hdc, ctypes.byref(r), borda)
                ri = wt.RECT(r.left + 3, r.top + 3, r.right - 3, r.bottom - 3)
                u32.FillRect(hdc, ctypes.byref(ri), fundo)
                g32.SetBkMode(hdc, 1)
                g32.SetTextColor(hdc, 0x64D2F0)                        # dourado (BGR)
                velha = g32.SelectObject(hdc, fonte)
                ri.left, ri.right, ri.top = ri.left + 14, ri.right - 14, ri.top + 9
                u32.DrawTextW(hdc, self.texto, -1, ctypes.byref(ri), 0x1 | 0x10 | 0x800)   # v135: centro, quebra a linha
                g32.SelectObject(hdc, velha)
                u32.EndPaint(hwnd, ctypes.byref(ps))
                return 0
            if msg == 0x0021:                                          # WM_MOUSEACTIVATE: nunca ativar
                return 3
            return u32.DefWindowProcW(hwnd, msg, wp, lp)

        self._proc = WNDPROC(proc)
        hinst = k32.GetModuleHandleW(None)
        wc = WNDCLASSW()
        wc.lpfnWndProc = self._proc
        wc.hInstance = hinst
        wc.hbrBackground = fundo
        wc.lpszClassName = u"CoopAviso"
        u32.RegisterClassW(ctypes.byref(wc))
        # TOPMOST | TRANSPARENT (cliques passam) | TOOLWINDOW | NOACTIVATE | LAYERED
        ex = 0x00000008 | 0x00000020 | 0x00000080 | 0x08000000 | 0x00080000
        u32.CreateWindowExW.restype = wt.HWND
        u32.CreateWindowExW.argtypes = [wt.DWORD, wt.LPCWSTR, wt.LPCWSTR, wt.DWORD, ctypes.c_int, ctypes.c_int,
                                        ctypes.c_int, ctypes.c_int, wt.HWND, wt.HMENU, wt.HINSTANCE, wt.LPVOID]
        hwnd = u32.CreateWindowExW(ex, u"CoopAviso", u"Warband Coop", 0x80000000, 0, 0, 100, 60,
                                   None, None, hinst, None)
        if not hwnd:
            log("aviso: nao consegui criar a janela")
            return
        u32.SetLayeredWindowAttributes(hwnd, 0, 235, 0x2)
        msg = wt.MSG()
        mostrando, ultimo, pintado = False, None, None
        medido, alt = None, 0
        while True:
            while u32.PeekMessageW(ctypes.byref(msg), None, 0, 0, 1):
                u32.TranslateMessage(ctypes.byref(msg))
                u32.DispatchMessageW(ctypes.byref(msg))
            jogo = self.achador() if self.quer else None
            if jogo:
                r = wt.RECT()
                u32.GetClientRect(jogo, ctypes.byref(r))
                p = wt.POINT(0, 0)
                u32.ClientToScreen(jogo, ctypes.byref(p))
                w = int(r.right * 0.70)
                # v135: a altura acompanha o texto (antes era 1 linha: o aviso de versoes diferentes saia cortado)
                if medido != (self.texto, w):
                    medido, alt = (self.texto, w), self.altura(u32, g32, wt, hwnd, fonte, self.texto, w - 34)
                ret = (p.x + (r.right - w) // 2, p.y + 24, w, max(50, alt + 24))
                if not mostrando or ret != ultimo or pintado != self.texto:
                    u32.SetWindowPos(hwnd, -1, ret[0], ret[1], ret[2], ret[3], 0x0010 | 0x0040)
                    u32.InvalidateRect(hwnd, None, True)
                    if not mostrando:
                        log("aviso: %s" % self.texto.encode("latin-1", "replace"))
                    mostrando, ultimo, pintado = True, ret, self.texto
            elif mostrando:
                u32.ShowWindow(hwnd, 0)
                mostrando, ultimo, pintado = False, None, None
            time.sleep(0.1)


def get_clipboard_text():
    """Le o texto da area de transferencia do Windows (CF_TEXT). Devolve None se nao der."""
    try:
        import ctypes
        user32 = ctypes.windll.user32
        kernel32 = ctypes.windll.kernel32
        user32.OpenClipboard.argtypes = [ctypes.c_void_p]
        user32.GetClipboardData.argtypes = [ctypes.c_uint]
        user32.GetClipboardData.restype = ctypes.c_void_p
        kernel32.GlobalLock.argtypes = [ctypes.c_void_p]
        kernel32.GlobalLock.restype = ctypes.c_void_p
        kernel32.GlobalUnlock.argtypes = [ctypes.c_void_p]
        if not user32.OpenClipboard(None):
            return None
        try:
            handle = user32.GetClipboardData(1)      # CF_TEXT
            if not handle:
                return None
            ptr = kernel32.GlobalLock(handle)
            if not ptr:
                return None
            try:
                return ctypes.c_char_p(ptr).value
            finally:
                kernel32.GlobalUnlock(handle)
        finally:
            user32.CloseClipboard()
    except Exception as e:
        log("nao consegui ler a area de transferencia: %s" % (e,))
        return None


def pos_realista(d):
    """v132: posicao, no comeco do save do WSE2, do numero do modo de salvamento (0 = "Realistic! No quitting without
    saving!": o menu Esc fica sem Salvar, Salvar como e Sair sem salvar; 1 = menu completo). None = formato que eu
    nao conheco: nao mexer. Ordem: "WRDR", versao, versao do modulo, 2 textos, nivel, dias (float), dias * 100000
    (int64), semente, MODO, dano ao jogador (0..2), dano aos amigos (0..2)."""
    try:
        if d[:4] != "WRDR":
            return None
        p = 12
        for _ in range(2):
            n = struct.unpack_from("<I", d, p)[0]
            if n > 1024:
                return None
            p += 4 + n
        nivel, dias, data = struct.unpack_from("<ifq", d, p)
        p += 20
        modo, dano1, dano2 = struct.unpack_from("<3i", d, p)
    except struct.error:
        return None
    if not 0 <= nivel <= 1000 or not 0 <= dias < 1e7 or abs(data / 100000.0 - dias) > 1 + dias * 1e-5:
        return None
    if modo not in (0, 1) or dano1 not in (0, 1, 2) or dano2 not in (0, 1, 2):
        return None
    return p


def sig_erro(e):
    return "%s %s" % (type(e).__name__, getattr(e, "errno", ""))


def liberar_dados(d):
    """v132: o mesmo save, sem o modo realista. O arquivo nao guarda soma de verificacao (o jogo so confere ao gravar)."""
    p = pos_realista(d)
    if p is None or d[p:p + 4] != "\0\0\0\0":
        return d
    return d[:p] + "\1\0\0\0" + d[p + 4:]


def liberar_arquivo(path):
    """v132: troca so esse numero, no proprio arquivo, e devolve a data exata (o save mais recente e escolhido por ela)."""
    with open(path, "rb") as f:
        d = f.read(4096)
    p = pos_realista(d)
    if p is None or d[p:p + 4] != "\0\0\0\0":
        return False
    import ctypes
    from ctypes import wintypes
    import msvcrt
    k32 = ctypes.windll.kernel32
    ft = wintypes.FILETIME()
    with open(path, "r+b") as f:
        h = wintypes.HANDLE(msvcrt.get_osfhandle(f.fileno()))
        ok = k32.GetFileTime(h, None, None, ctypes.byref(ft))
        f.seek(p)
        f.write("\1\0\0\0")
        f.flush()
        if ok:
            k32.SetFileTime(h, None, None, ctypes.byref(ft))
    return True


def preparar_mundo(path, size):
    """(tipo, dados) do save para a rede; (None, None) se ele mudou ou nao deu para ler"""
    try:
        with open(path, "rb") as f:
            data = f.read()
    except (IOError, OSError) as e:
        log("nao consegui ler %s: %s" % (path, e))
        return None, None
    if len(data) != size:
        return None, None
    return "Z", zlib.compress(liberar_dados(data), 6)


class Helper(object):
    def __init__(self, luadir, savedir=None, gamedir=None, sair_com_jogo=False):
        j = lambda n: os.path.join(luadir, n)
        module_name = os.path.basename(os.path.dirname(os.path.abspath(luadir)))
        self.module_name = module_name                                                   # v60
        self.game_dir = os.path.abspath(os.path.join(luadir, os.pardir, os.pardir, os.pardir))
        if gamedir:                                  # v89: o coop_launcher informa a pasta do jogo
            self.game_dir = os.path.abspath(gamedir)
        log("pasta do jogo: %s" % self.game_dir)
        # v89: aberto pelo coop_launcher: sai sozinho quando o jogo fecha (ou se o jogo nunca abrir em 15 min)
        self.sair_com_jogo = sair_com_jogo
        self.inicio = time.time()
        self.ja_viu_jogo = False
        self.sair_em = None
        self.battle_path = j("coop_batalha.txt")
        self.pvp_proc = None
        self.save_forcado = savedir
        self.save_dir = find_save_dir(module_name, savedir)
        self.lua_dir = luadir                                                            # v78
        self.saves = 0
        self.newest = ""
        self.newest_sig = None       # (nome, tamanho, data) do save mais recente (sem contar o mundo recebido)
        self.coop_world = 0          # 1 = existe coop_mundo.sav nesta pasta de saves
        self.last_save_scan = 0.0
        self.tx = None               # envio em andamento (host)
        self.sent_sig = None         # o que ja foi enviado ao cliente atual
        self.rx_file = None          # recebimento em andamento (cliente)
        log("pasta de saves: %s" % self.save_dir)
        # limpeza do nome antigo (o jogo nao listava "coop_mundo.sav")
        for old in ("coop_mundo.sav", "coop_mundo.sav.part", "sg99.sav", "sg99.sav.part"):
            try:
                os.remove(os.path.join(self.save_dir, old))
                log("removi o arquivo antigo %s" % old)
            except (OSError, IOError):
                pass
        self.cmd_path = j("coop_cmd.txt")
        self.cobrir_path = j("coop_cobrir.txt")          # v67: 1 = tela preta por cima do jogo (indo para a batalha)
        write_text(self.cobrir_path, "0\r\n")
        self.cobrir_t, self.cobrir_ate, self.cobrir_off = 0, 0, None
        self.cobertura, self.janela_jogo, self.janela_t = None, None, 0
        self.out_path = j("coop_out.txt")
        self.in_path = j("coop_in.txt")
        self.snap_out_path = j("coop_snap_out.txt")      # canal S: replica do mundo (posicoes dos grupos...)
        self.snap_in_path = j("coop_snap_in.txt")
        self.snap_seq = 0
        self.last_snap_out = read_text(self.snap_out_path)
        # v96: canal B: duelo na mesma janela (estado do meu personagem ~20 vezes por segundo, so durante o duelo)
        self.dl_out_path = j("coop_dl_out.txt")
        self.dl_in_path = j("coop_dl_in.txt")
        self.dl_seq, self.dl_t, self.dl_n = 0, 0.0, [0, 0]
        self.last_dl_out = (read_text(self.dl_out_path) or "").strip()   # sobra de antes: nao manda de novo
        self.status_path = j("coop_status.txt")
        self.clip_path = j("coop_clip.txt")

        self.mode = "idle"        # idle | host | join
        self.state = "idle"       # idle | waiting | connecting | connected | error
        self.detail = ""
        self.target = ""
        self.ip = ""
        self.port = 0

        self.listener = None
        self.sock = None
        self.buf = ""
        self.in_seq = 0
        self.last_sent = 0.0
        self.last_recv = 0.0
        self.next_connect = 0.0

        self.last_cmd = read_text(self.cmd_path)    # comandos antigos nao sao repetidos
        self.last_out = read_text(self.out_path)    # mensagens antigas nao sao reenviadas
        self.last_status_text = None
        self.last_status_time = 0.0

        # mundo recebido do host: apagado automaticamente (so no cliente)
        self.marker_path = os.path.join(self.save_dir, MARKER_NAME)
        self.purge_pending = False
        self.purge_why = ""
        self.purge_next = 0.0
        self.purge_fail_logged = False
        self.world_taken = False       # cliente: o jogo ja carregou o mundo (nao aceita outro)
        self.taken_logged = False
        self.client_taken = False      # host: o cliente ja carregou o mundo (nao reenviar)
        self.game_hint = GAME_HINT
        self.game_seen = False
        self.game_gone = 0
        self.game_next = 0.0
        self.extras = Extras(self, write_text, read_text, log, CHUNK, TIMEOUT, preparar_mundo)

    # ------------------------------------------------------------ estado
    def set_state(self, state, detail=""):
        if state != self.state or detail != self.detail:
            log("estado: %s %s" % (state, detail))
        self.state = state
        self.detail = detail
        self.write_status(force=True)

    def liberar_saves(self, now):
        """v132: saves do modo realista ganham de volta os botoes de salvar e sair do menu Esc."""
        vistos = self.__dict__.setdefault("liberados", {})
        try:
            nomes = os.listdir(self.save_dir)
        except (OSError, IOError):
            return
        for name in nomes:
            if not re.match(r"^sg\d\d\.sav$", name.lower()):
                continue
            path = os.path.join(self.save_dir, name)
            try:
                sig = (os.path.getsize(path), os.path.getmtime(path))
                if vistos.get(path) == sig or 0 <= now - sig[1] < 1.5:      # ja visto, ou ainda sendo gravado
                    continue
                if liberar_arquivo(path):
                    log("%s estava no modo realista: liberei Salvar e Sair sem salvar no menu Esc" % name)
                vistos[path] = sig
            except Exception as e:                      # em uso: tenta de novo na proxima volta
                if vistos.get(path + "|erro") != sig_erro(e):
                    vistos[path + "|erro"] = sig_erro(e)
                    log("nao consegui conferir o modo de salvamento do %s: %s" % (name, e))

    def scan_saves(self):
        """Conta os arquivos .sav da pasta de saves (a cada 2 segundos)."""
        now = time.time()
        if now - self.last_save_scan < 2.0:
            return
        self.last_save_scan = now
        self.liberar_saves(now)
        count, newest, newest_time, newest_size = 0, "", 0, 0
        cw = 0
        send_name, send_time, send_size = "", 0, 0
        try:
            for name in os.listdir(self.save_dir):
                low = name.lower()
                # o jogo cria "last_savegame_backup.sav" sozinho e ele NAO aparece na lista de Carregar Jogo
                if low.endswith(".sav") and not low.startswith("last_savegame"):
                    count += 1
                    path = os.path.join(self.save_dir, name)
                    t = os.path.getmtime(path)
                    size = os.path.getsize(path)
                    if t > newest_time:
                        newest, newest_time, newest_size = name, t, size
                    if low == WORLD_NAME:
                        # v94: o botao Carregar Jogo do PC2 so aparece 1 s depois do mundo chegar inteiro (e sem
                        # outro mundo chegando), para nunca carregar um save que ainda vai ser trocado
                        cw = 1 if (now - t >= 1.0 and self.rx_file is None) else 0
                    elif t > send_time:
                        send_name, send_time, send_size = name, t, size
        except (OSError, IOError):
            pass
        if count != self.saves or newest != self.newest:
            log("saves na pasta: %d (mais recente: %s)" % (count, newest or "-"))
        self.saves, self.newest = count, newest
        self.coop_world = cw
        # candidato a ser mandado ao cliente: o save mais recente que NAO e o mundo recebido
        self.newest_sig = (send_name, send_size, send_time) if send_name else None

    def ips_lan(self, now):
        # v62: IPs de rede local (192.168.x, 10.x, 172.16-31.x) deste PC, relidos a cada 60 s. O jogo manda ao
        # outro PC: na batalha entre jogadores, se os dois estao na mesma rede, conecta pelo IP local
        if now - getattr(self, "lan_t", 0) < 60:
            return getattr(self, "lan_txt", "")
        self.lan_t = now
        ips = []
        try:
            for info in socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET):
                ip = info[4][0]
                p = ip.split(".")
                privado = ip.startswith("192.168.") or ip.startswith("10.") or \
                          (len(p) == 4 and p[0] == "172" and 16 <= int(p[1]) <= 31)
                if privado and ip not in ips:
                    ips.append(ip)
        except Exception:
            pass
        self.lan_txt = ",".join(ips[:4])
        return self.lan_txt

    def write_status(self, force=False):
        now = time.time()
        self.scan_saves()
        try:
            newest = self.newest.encode("ascii", "replace")
        except Exception:
            newest = ""
        text = "state=%s\r\nrole=%s\r\npeer=%d\r\ntarget=%s\r\ndetail=%s\r\nbeat=%d\r\nsaves=%d\r\nnewest=%s\r\ncoopworld=%d\r\nlan=%s\r\n" % (
            self.state, self.mode, 1 if self.sock is not None else 0,
            self.target, self.detail, int(now), self.saves, newest, self.coop_world, self.ips_lan(now))
        # v90: modulo do meu jogo e do outro; modok=0 -> o Lua nao deixa a batalha entre jogadores comecar
        ok = self.modulos_ok()
        text += "mod=%s\r\npeermod=%s\r\nmodok=%s\r\n" % (
            self.meu_modulo(), getattr(self, "peer_module", None) or "", "" if ok is None else ("1" if ok else "0"))
        text += self.extras.status()
        if force or now - self.last_status_time >= STATUS_EVERY:
            self.last_status_time = now
            write_text(self.status_path, text)

    # ------------------------------------------------------------ mundo recebido: apagar
    def mark_world_received(self, size):
        try:
            write_text(self.marker_path, "world=%s\r\nsize=%d\r\ntime=%d\r\n" % (WORLD_NAME, size, int(time.time())))
        except Exception as e:
            log("nao consegui gravar a marca do mundo recebido: %s" % (e,))

    def reset_taken(self):
        self.world_taken = False
        self.taken_logged = False
        self.client_taken = False

    def mark_taken(self):
        """Cliente: o jogo carregou o mundo. Apaga o arquivo e avisa o host para nao reenviar."""
        self.world_taken = True
        self.taken_logged = False
        self.abort_rx()
        if self.sock is not None:
            self.send_line("T")
        self.request_purge("o jogo ja carregou o mundo")

    def request_purge(self, why):
        """Pede para apagar o mundo que este PC recebeu do host (ele e refeito a cada conexao)."""
        if not os.path.exists(self.marker_path) and not os.path.exists(os.path.join(self.save_dir, WORLD_NAME + ".part")):
            return                                   # nada recebido por este programa: nao ha o que apagar
        if not self.purge_pending:
            log("vou apagar o mundo recebido do host (%s)" % why)
        self.purge_pending = True
        self.purge_why = why
        self.purge_next = 0.0
        self.purge_fail_logged = False

    # v93: + o personagem de cada mundo (coop_perfil_m<id>.txt) e as copias do vinculo (coop_perfil_id_<pid>.txt).
    # Para "apagar" um desses, o criador ZERA o arquivo (um arquivo apagado voltaria da copia).
    BACKUP_PADROES = (r"^coop_perfil\.txt$", r"^coop_pc2_mundo_-?\d+\.txt$", r"^coop_pc2_estado\.txt$",
                      r"^coop_perfil_m\d+\.txt$", r"^coop_perfil_id_\d+\.txt$")

    def backup_dados(self):
        """v78: o personagem do PC2 (coop_perfil.txt) e o estado dele em cada mundo (coop_pc2_mundo_*.txt) ficam na
        pasta lua do mod: trocar a pasta warband_coop inteira apagava tudo (o PC2 virava o personagem do host).
        Agora ha uma copia em Documentos\\Mount&Blade Warband WSE2\\<modulo>\\coop_backup: o que mudar na pasta lua
        e copiado para la (a cada 30 s). v109: a copia NAO e mais restaurada sozinha (apagar o perfil = chave nova)."""
        now = time.time()
        if now - getattr(self, "backup_t", 0) < 30.0:
            return
        self.backup_t = now
        import shutil
        dest = os.path.join(os.path.dirname(self.save_dir), "coop_backup")
        try:
            if not os.path.isdir(dest):
                os.makedirs(dest)
            # v109: NADA volta sozinho da copia. Os arquivos de perfil sao a "chave" do personagem do PC2: quem apaga
            # joga a chave fora (o mundo pede um personagem novo). Antes o auxiliar restaurava tudo ao abrir e o PC2
            # recebia de volta um personagem que nao estava mais na pasta. A copia continua (so para recuperar a mao).
            for nome in os.listdir(self.lua_dir):               # o que mudou vai para a copia
                if any(re.match(p, nome) for p in self.BACKUP_PADROES):
                    src, cop = os.path.join(self.lua_dir, nome), os.path.join(dest, nome)
                    if os.path.getsize(src) > 0 and (not os.path.exists(cop) or
                                                     os.path.getmtime(src) > os.path.getmtime(cop) + 1):
                        shutil.copy2(src, cop)
            self.esquecer_apagados(dest)                        # v135
        except (IOError, OSError) as e:
            if not getattr(self, "backup_erro", False):
                self.backup_erro = True
                log("backup: erro %s" % (e,))

    INSTALADO = "coop_instalado.txt"

    def pastas_backup(self):
        """v135: as copias deste modulo e dos outros nomes do mod (Oficina x Modules): o progresso e o mesmo."""
        meu = os.path.join(os.path.dirname(self.save_dir), "coop_backup")
        L = [meu]
        if self.module_name.lower().endswith("_teste2"):
            return L
        raiz = os.path.dirname(os.path.dirname(self.save_dir))
        try:
            for nome in sorted(os.listdir(raiz)):
                p = os.path.join(raiz, nome, "coop_backup")
                if not nome.lower().endswith("_teste2") and os.path.isdir(p) and \
                        os.path.normcase(p) != os.path.normcase(meu):
                    L.append(p)
        except (IOError, OSError):
            pass
        return L

    def restaurar_dados(self):
        """v135 (relato: "ao trocar de versao o progresso do jogador 2 some, o do jogador 1 nao"): o progresso do PC1
        fica no save (Documentos); o do PC2 fica na pasta lua do mod, e reinstalar o mod, trocar a pasta ou passar da
        Oficina para a copia manual comecava com ela vazia. Agora uma pasta lua NOVA (sem a marca coop_instalado.txt e
        sem personagem de nenhum mundo) recebe de volta a copia de Documentos. Regra da v109 mantida: numa pasta ja
        usada, arquivo que o jogador apagou NAO volta; e nada que existe (nem zerado) e sobrescrito."""
        marca = os.path.join(self.lua_dir, self.INSTALADO)
        if os.path.exists(marca):
            return 0
        voltou = []
        try:
            aqui = os.listdir(self.lua_dir)
            usada = [n for n in aqui if re.match(r"^coop_perfil_(m|id_)\d+\.txt$|^coop_pc2_mundo_-?\d+\.txt$", n)]
            if not usada:
                import shutil
                novo = {}                                   # nome -> a copia mais nova
                for pasta in self.pastas_backup():
                    if not os.path.isdir(pasta):
                        continue
                    for nome in os.listdir(pasta):
                        p = os.path.join(pasta, nome)
                        if nome in aqui or not any(re.match(x, nome) for x in self.BACKUP_PADROES) or \
                                os.path.getsize(p) == 0:
                            continue
                        if nome not in novo or os.path.getmtime(p) > os.path.getmtime(novo[nome]):
                            novo[nome] = p
                for nome in sorted(novo):
                    tmp = os.path.join(self.lua_dir, nome + ".tmp")
                    shutil.copy2(novo[nome], tmp)
                    os.rename(tmp, os.path.join(self.lua_dir, nome))
                    voltou.append(nome)
            self.marcar_instalado()
        except (IOError, OSError) as e:
            log("progresso do jogador 2: erro ao recuperar a copia: %s" % (e,))
        if voltou:
            log("progresso do jogador 2 recuperado da copia: %s" % ", ".join(voltou))
            if any("_m" in n or "_mundo_" in n for n in voltou):
                self.avisar_por(12.0, txt_idioma(self.lua_dir,
                    u"Pasta nova do mod: o progresso do jogador 2 foi recuperado da cópia de segurança.",
                    u"New mod folder: player 2's progress was restored from the backup.",
                    u"Yeni mod klasörü: 2. oyuncunun ilerlemesi yedekten geri yüklendi."))
        return len(voltou)

    def marcar_instalado(self):
        """a marca guarda os arquivos que existem: se um deles sumir ou for zerado, foi o jogador que apagou"""
        nomes = sorted(n for n in os.listdir(self.lua_dir) if any(re.match(p, n) for p in self.BACKUP_PADROES) and
                       os.path.getsize(os.path.join(self.lua_dir, n)) > 0)
        txt = "\r\n".join(["# nao apague: marca de que esta pasta ja foi usada (progresso do jogador 2)"] + nomes) + "\r\n"
        marca = os.path.join(self.lua_dir, self.INSTALADO)
        if read_text(marca) != txt:
            write_text(marca, txt)
        return nomes

    def esquecer_apagados(self, dest):
        """v135: personagem apagado pelo jogador: a copia dele sai de coop_backup (vai para coop_backup\\apagados), para
        nao voltar numa instalacao futura."""
        marca = os.path.join(self.lua_dir, self.INSTALADO)
        if not os.path.exists(marca):
            return
        antes = [n.strip() for n in (read_text(marca) or "").splitlines()]
        antes = [n for n in antes if any(re.match(p, n) for p in self.BACKUP_PADROES)]
        for nome in antes:
            aqui = os.path.join(self.lua_dir, nome)
            cop = os.path.join(dest, nome)
            if (not os.path.exists(aqui) or os.path.getsize(aqui) == 0) and os.path.exists(cop):
                fora = os.path.join(dest, "apagados")
                if not os.path.isdir(fora):
                    os.makedirs(fora)
                alvo = os.path.join(fora, nome)
                if os.path.exists(alvo):
                    alvo = os.path.join(fora, "%s_%s" % (time.strftime("%Y%m%d_%H%M%S"), nome))
                os.rename(cop, alvo)
                log("progresso do jogador 2: %s foi apagado na pasta do mod; copia guardada em %s" % (nome, alvo))
        self.marcar_instalado()

    def guardar_save_local(self):
        """v72 (PC2): um sg08.sav que este programa NAO recebeu do host (o jogo do PC2 salvou por cima do mundo
        recebido) nunca pode ser carregado de novo: o mundo ja esta trocado para o PC2 e trocar outra vez inverte
        tudo (feudos, reino, nomes). Sai da lista de saves (renomeado para .bak, nada e apagado)."""
        if self.mode != "join" or self.rx_file is not None:
            return
        now = time.time()
        if now - getattr(self, "local_t", 0) < 2.0:
            return
        self.local_t = now
        final = os.path.join(self.save_dir, WORLD_NAME)
        if not os.path.exists(final):
            return
        try:
            mtime = os.path.getmtime(final)
            marca = read_text(self.marker_path) or ""
            m = re.search(r"time=(\d+)", marca)
            if m and mtime <= int(m.group(1)) + 5:
                return                                 # e o mundo que veio do host
            destino = os.path.join(self.save_dir, "sg08_salvo_no_pc2_%s.bak" % time.strftime("%Y%m%d_%H%M%S"))
            os.rename(final, destino)
            if os.path.exists(self.marker_path):
                os.remove(self.marker_path)
            self.last_save_scan = 0.0
            log("o jogo salvou por cima do mundo recebido (sg08.sav): tirei da lista -> %s" % destino)
        except (IOError, OSError) as e:
            if not getattr(self, "local_fail_logged", False):
                self.local_fail_logged = True
                log("nao consegui tirar o save local sg08.sav agora (%s); tento de novo" % (e,))

    def try_purge(self):
        if not self.purge_pending or time.time() < self.purge_next:
            return
        self.purge_next = time.time() + PURGE_RETRY
        final = os.path.join(self.save_dir, WORLD_NAME)
        part = final + ".part"
        marked = os.path.exists(self.marker_path)
        try:
            if os.path.exists(part):
                os.remove(part)
            if marked and os.path.exists(final):      # so apaga o que este programa gravou (tem marca)
                os.remove(final)
                log("mundo recebido apagado: %s (%s)" % (final, self.purge_why))
            if marked:
                os.remove(self.marker_path)
            self.purge_pending = False
            self.last_save_scan = 0.0                 # atualiza a contagem de saves na hora
        except (IOError, OSError) as e:
            if not self.purge_fail_logged:            # arquivo em uso (jogo aberto): tenta de novo a cada segundo
                self.purge_fail_logged = True
                log("nao consegui apagar o mundo agora (%s); vou tentar de novo" % (e,))

    def check_game(self, first=False):
        """Detecta o jogo fechado: apaga o mundo recebido (e desconecta, se for cliente)."""
        now = time.time()
        if first:
            r = game_running(self.game_hint)
        else:
            # v120m (teste 20/12): o tasklist rodava no laco principal e, com os dois jogos pesando o PC, demorou ~7 s
            # logo depois de uma luta do torneio: o auxiliar nao mandou nem o "H" e o outro lado derrubou a conexao
            # (TIMEOUT). Agora roda numa thread; o laco so le o resultado quando ele fica pronto
            th = getattr(self, "game_th", None)
            if th is not None:
                if th.is_alive():
                    return
                self.game_th = None
                r = self.game_th_res[0]
            else:
                if now < self.game_next:
                    return
                self.game_next = now + GAME_CHECK_EVERY
                import threading
                res = [None]
                def _ver(hint=self.game_hint, res=res):
                    res[0] = game_running(hint)
                self.game_th_res = res
                self.game_th = threading.Thread(target=_ver)
                self.game_th.daemon = True
                self.game_th.start()
                return
        if r is None:
            return
        if r:
            if not self.game_seen:
                log("jogo detectado")
                self.ajustar_modulo()                 # v89e: saves e servidor no modulo que o jogo esta usando
                self.restaurar_dados()                # v135: pasta do mod nova -> progresso do PC2 volta da copia
            self.game_seen = True
            self.ja_viu_jogo = True
            self.game_gone = 0
            self.sair_em = None
            return
        if first:
            self.request_purge("sobra de uma sessao anterior")
            return
        if self.game_seen:
            self.game_gone += 1
            if self.game_gone >= 2:                   # 2 verificacoes seguidas (~6 s) sem o jogo
                self.game_seen = False
                self.game_gone = 0
                log("o jogo foi fechado")
                if self.mode == "join":
                    self.cmd_stop()
                self.request_purge("o jogo foi fechado")
                if self.sair_com_jogo:
                    self.sair_em = now + 3.0          # v89: da tempo de apagar o mundo recebido e sai

    def sync_idioma(self):
        """v89c: idioma DO MOD (independente do jogo): lua\\coop_idioma.txt, gravado pelo coop_launcher. So muda o
        texto padrao da tela preta; o Lua e o module system leem o mesmo arquivo."""
        now = time.time()
        if now < getattr(self, "idioma_t", 0):
            return
        self.idioma_t = now + 5.0
        idioma = idioma_do_mod(self.lua_dir)
        Cobertura.TEXTO = {"en": u"Loading battle...", "tr": u"Savaş yükleniyor..."}.get(idioma, u"Carregando batalha...")
        if idioma != getattr(self, "idioma", None):
            self.idioma = idioma
            log("idioma do mod: %s" % idioma)

    # ------------------------------------------------------------ v90: os dois no mesmo modulo
    def meu_modulo(self):
        return getattr(self, "game_module", None) or self.module_name

    def modulos_ok(self):
        """None = nao da para saber (sem conexao / o outro nao disse); True/False = mesmo modulo ou nao."""
        if self.sock is None or not getattr(self, "peer_module", None) or not getattr(self, "game_module", None):
            return None
        def nome(m):                                   # v115: a copia do teste no mesmo PC conta como o mesmo modulo
            return re.sub(r"_teste2$", "", m.strip().lower())
        return nome(self.game_module) == nome(self.peer_module)

    def check_modulos(self):
        ok = self.modulos_ok()
        if ok is False:
            if not getattr(self, "mod_aviso", False):
                self.mod_aviso = True
                txt = txt_idioma(self.lua_dir,
                                 u"Os dois jogadores precisam abrir o MESMO módulo no launcher do WSE2. Você: %s | Outro jogador: %s",
                                 u"Both players must open the SAME module in the WSE2 launcher. You: %s | Other player: %s",
                                 u"İki oyuncu da WSE2 başlatıcısında AYNI modülü açmalı. Siz: %s | Diğer oyuncu: %s")
                if not getattr(self, "aviso", None):
                    self.aviso = Aviso(self.achar_jogo)
                self.aviso.mostrar(txt % (self.game_module.decode("latin-1", "replace") if isinstance(self.game_module, str) else self.game_module,
                                          self.peer_module.decode("latin-1", "replace") if isinstance(self.peer_module, str) else self.peer_module))
                log("MODULOS DIFERENTES: eu %s, o outro %s (a batalha nao funciona assim)" % (self.game_module, self.peer_module))
        elif getattr(self, "mod_aviso", False):
            self.mod_aviso = False
            if getattr(self, "perfil_estado", 0) == 0 and getattr(self, "aviso", None):
                self.aviso.esconder()

    def minha_versao(self):
        """v117: a versao do mod = a da linha 'main.lua vNNN carregado' do lua\\main.lua (o auxiliar e o main.lua
        vem no mesmo pacote). Lida uma vez."""
        v = getattr(self, "_versao", None)
        if v is None:
            v = "?"
            try:
                with open(os.path.join(self.lua_dir, "main.lua"), "rb") as f:
                    m = re.search(r'log\("main\.lua (v[0-9A-Za-z]+) carregado', f.read())
                if m:
                    v = m.group(1)
            except Exception:
                pass
            self._versao = v
        return v

    def check_versao(self):
        """v117: relato de jogadores (dano 0 na batalha entre jogadores, sem saque): o host estava com a v114 e o
        outro com a v116c (a Oficina nao tinha atualizado num dos PCs). As regras dos golpes mudaram entre elas, e
        cada lado jogava fora o golpe esperando o outro aplicar. Agora os auxiliares trocam a versao (linha V|) e,
        se for diferente (ou o outro nao mandar nada em 10 s = versao de antes da v117), aparece um aviso."""
        if self.sock is None and getattr(self, "versao_aviso", None):
            self.versao_aviso = None                   # v135: a conexao acabou: o aviso sai da tela
            if getattr(self, "aviso", None) and not getattr(self, "mod_aviso", False):
                self.aviso.esconder()
        if self.sock is None or not getattr(self, "peer_module", None):
            return
        meu, dele = self.minha_versao(), getattr(self, "peer_versao", None)
        if dele is None and time.time() - getattr(self, "versao_t0", time.time()) < 10.0:
            return
        if dele is not None and (dele == meu or meu == "?" or dele == "?"):
            if getattr(self, "versao_aviso", None):
                self.versao_aviso = None
                if getattr(self, "aviso", None) and not getattr(self, "mod_aviso", False):
                    self.aviso.esconder()
            return
        chave = (id(self.sock), dele)
        if getattr(self, "versao_aviso", None) == chave:
            return
        self.versao_aviso = chave
        dele_txt = dele or txt_idioma(self.lua_dir, u"mais antiga que a v117", u"older than v117", u"v117'den eski")
        txt = txt_idioma(self.lua_dir,
                         u"Os dois jogadores estão com versões DIFERENTES do mod (você: %s | outro jogador: %s). "
                         u"Batalhas, golpes e saque não funcionam assim. Feche o jogo, atualize o mod na Steam "
                         u"(Biblioteca > Mount & Blade: Warband > Oficina) nos dois PCs e abra de novo.",
                         u"The two players have DIFFERENT versions of the mod (you: %s | other player: %s). "
                         u"Battles, hits and loot do not work like this. Close the game, update the mod on Steam "
                         u"(Library > Mount & Blade: Warband > Workshop) on both PCs and open it again.",
                         u"İki oyuncu modun FARKLI sürümlerini kullanıyor (siz: %s | diğer oyuncu: %s). "
                         u"Savaşlar, vuruşlar ve ganimet böyle çalışmaz. Oyunu kapatın, iki bilgisayarda da modu "
                         u"Steam'de güncelleyin (Kütüphane > Mount & Blade: Warband > Atölye) ve yeniden açın.")
        if not getattr(self, "aviso", None):
            self.aviso = Aviso(self.achar_jogo)
        self.aviso.mostrar(txt % (meu, dele_txt))
        log("VERSOES DIFERENTES DO MOD: eu %s, o outro %s" % (meu, dele or "antiga (sem V|)"))

    # ------------------------------------------------------------ v90: perfil de multiplayer
    def cmd_perfil_mp(self, sub):
        """criar: abre a tela de perfis (clica no botao Multiplayer invisivel) e mostra o aviso; quando o perfil
        aparece no profiles.dat, o aviso pede para voltar ao menu. ok: o jogo voltou ao menu com perfil -> some."""
        if sub == "ok":
            self.perfil_estado = 0
            if getattr(self, "aviso", None):
                self.aviso.esconder()
            log("perfil de multiplayer pronto; aviso fechado")
            return
        if not getattr(self, "aviso", None):
            self.aviso = Aviso(self.achar_jogo)
        self.aviso.mostrar(txt_idioma(self.lua_dir, u"Crie um perfil de multiplayer (necessário para as batalhas do coop)",
                                      u"Create a multiplayer profile (needed for coop battles)",
                                      u"Bir çok oyunculu profil oluşturun (coop savaşları için gerekli)"))
        self.perfil_estado, self.perfil_t = 1, 0
        if not hasattr(self, "auto"):
            self.auto = AutoClique()
        self.auto.comecar_mp()

    def en(self):
        return idioma_do_mod(self.lua_dir) == "en"

    def avisar_por(self, seg, texto):
        """v92: faixa de aviso no alto do jogo por alguns segundos."""
        try:
            if not getattr(self, "aviso", None):
                self.aviso = Aviso(self.achar_jogo)
            self.aviso.mostrar(texto)
            self.aviso_ate = time.time() + seg
        except Exception as e:
            log("aviso: erro: %s" % (e,))

    def check_aviso_tempo(self):
        ate = getattr(self, "aviso_ate", None)
        if ate is None or time.time() < ate:
            return
        self.aviso_ate = None
        if getattr(self, "perfil_estado", 0) == 0 and not getattr(self, "mod_aviso", False) and getattr(self, "aviso", None):
            self.aviso.esconder()

    def check_perfil(self):
        if getattr(self, "perfil_estado", 0) != 1:
            return
        now = time.time()
        if now - getattr(self, "perfil_t", 0) < 1.0:
            return
        self.perfil_t = now
        n = perfis_multiplayer()
        if n and n > 0:
            self.perfil_estado = 2
            self.aviso.mostrar(txt_idioma(self.lua_dir, u"Perfil criado! Volte ao menu principal (botão Anterior)",
                                          u"Profile created! Go back to the main menu (Back button)",
                                          u"Profil oluşturuldu! Ana menüye dönün (Geri düğmesi)"))
            log("perfil de multiplayer criado")

    def ajustar_modulo(self):
        """v89e: o jogo pode estar no modulo "Warband Coop (Steam Workshop)" (entrada da Oficina no launcher do WSE2)
        em vez de warband_coop: a pasta de saves e outra (o mundo enviado/recebido ia para a pasta errada) e o
        servidor da batalha tem que abrir o MESMO modulo."""
        mod = modulo_do_jogo()
        if not mod:
            return
        self.game_module = mod
        # v89f: a pasta lua do modulo em uso tem que ser a deste auxiliar (o jogo e o auxiliar conversam por arquivos
        # nela). Ex.: launcher da pasta de desenvolvimento + entrada da Oficina no launcher do WSE2. Se for outra,
        # relanca o auxiliar (mesma janela) com a pasta certa.
        esperada = lua_do_modulo(self.game_dir, mod)
        a = ARGS[0]
        if esperada and os.path.isdir(esperada) and caminho_real(esperada) != caminho_real(self.lua_dir) \
                and a is not None and not a.relancado:
            log("o jogo esta no modulo '%s' (pasta lua %s), diferente da deste auxiliar: relancando" % (mod, esperada))
            self.relancar(esperada)
            return
        pasta = re.sub(r"\s*\(Steam Workshop\)\s*$", "", mod, flags=re.I).strip() or mod
        nova = find_save_dir(pasta, getattr(self, "save_forcado", None))
        if os.path.normcase(nova) != os.path.normcase(self.save_dir):
            log("o jogo esta no modulo '%s': pasta de saves trocada para %s" % (mod, nova))
            self.save_dir = nova
            self.marker_path = os.path.join(self.save_dir, MARKER_NAME)
            self.last_save_scan = 0.0
        else:
            log("modulo do jogo: %s (pasta de saves confere)" % mod)

    def relancar(self, luadir):
        """v89f: abre outro auxiliar (na mesma janela) com a pasta lua certa e este encerra."""
        a = ARGS[0]
        script = os.path.abspath(__file__)
        # o auxiliar que vai rodar e o da pasta do modulo em uso (a versao dele), se existir
        outro = os.path.join(os.path.dirname(luadir), "coop_tools", "coop_helper.py")
        if os.path.exists(outro):
            script = outro
        cmd = [sys.executable, "-S", script, "--luadir", luadir, "--gamedir", self.game_dir, "--relancado"]
        if a.sair_com_jogo:
            cmd.append("--sair-com-jogo")
        if a.savedir:
            cmd += ["--savedir", a.savedir]
        env = dict(os.environ)
        env["COOP_HELPER_CONTINUA"] = "1"
        try:
            import ctypes
            if MUTEX[0]:
                ctypes.windll.kernel32.CloseHandle(MUTEX[0])
                MUTEX[0] = None
            subprocess.Popen(cmd, env=env, cwd=os.path.dirname(script))
            self.relancou = True
        except Exception as e:
            log("nao consegui relancar o auxiliar: %s" % (e,))

    def deve_sair(self):
        """v89 (--sair-com-jogo): True quando o auxiliar aberto pelo coop_launcher ja pode encerrar."""
        if getattr(self, "relancou", False):
            log("auxiliar relancado com a pasta lua do modulo do jogo; este encerra")
            return True
        if not self.sair_com_jogo:
            return False
        now = time.time()
        if self.sair_em is not None and now >= self.sair_em:
            if not self.purge_pending or now >= self.sair_em + 30:
                log("o jogo fechou: encerrando o auxiliar")
                return True
        if not self.ja_viu_jogo and now - self.inicio > 900 and now >= getattr(self, "sem_jogo_prox", 0):
            # o launcher do WSE2 ainda aberto (jogador escolhendo): espera mais
            self.sem_jogo_prox = now + 30
            if game_running("wse2_launcher") is True:
                return False
            log("o jogo nao abriu em 15 min: encerrando o auxiliar")
            return True
        return False

    # ------------------------------------------------------------ conexao
    def close_all(self):
        self.extras.fechar("host_closed")
        self.extras.cliente_zerar()
        for s in (self.sock, self.listener):
            if s is not None:
                try:
                    s.close()
                except Exception:
                    pass
        self.sock = None
        self.listener = None
        self.buf = ""

    def cmd_stop(self):
        self.limpar_falhas()
        era_cliente = (self.mode == "join")
        self.reset_taken()
        self.close_all()
        self.mode = "idle"
        self.target = ""
        self.set_state("idle", "")
        if era_cliente:
            self.request_purge("o PC2 desconectou")

    def cmd_host(self, port):
        self.limpar_falhas()
        self.close_all()
        self.mode = "host"
        self.port = port
        self.target = "porta %d" % port
        try:
            l = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
            l.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            l.bind(("0.0.0.0", port))
            l.listen(4)
            l.setblocking(0)
            self.listener = l
            log("HOST aguardando na porta %d ..." % port)
            self.set_state("waiting", "")
        except Exception as e:
            self.mode = "idle"
            log("nao foi possivel abrir a porta %d: %s" % (port, e))
            self.set_state("error", txt_idioma(self.lua_dir,
                           "nao foi possivel abrir a porta %d (outro programa ou outro jogo aberto usa ela?)",
                           "could not open port %d (is another program or another game using it?)",
                           "%d portu acilamadi (baska bir program veya oyun mu kullaniyor?)") % port)

    def cmd_join(self, ip, port):
        self.limpar_falhas()
        self.reset_taken()
        self.close_all()
        self.mode = "join"
        self.ip = ip
        self.port = port
        self.target = "%s:%d" % (ip, port)
        self.next_connect = 0.0
        log("CLIENTE vai conectar em %s" % self.target)
        self.set_state("connecting", "")

    def drop(self, why, reason="lost"):
        if self.sock is not None:
            try:
                self.sock.close()
            except Exception:
                pass
        self.sock = None
        self.buf = ""
        self.tx = None
        self.reset_taken()
        self.abort_rx()
        self.extras.fechar("p2_left")
        self.extras.cliente_zerar()
        log("conexao encerrada: %s" % why)
        if self.mode == "host":
            self.set_state("waiting", "")          # o host continua esperando outro jogador
        else:
            self.mode = "idle"                     # o cliente nao fica tentando sozinho
            self.target = ""
            self.set_state("idle", reason)         # host_closed = o host fechou | lost = erro/sem resposta
            self.request_purge("conexao com o host encerrada")

    def check_command(self):
        text = read_text(self.cmd_path)
        if text is None or text == self.last_cmd:
            return
        self.last_cmd = text
        parts = text.strip().split("|")
        if len(parts) < 2:
            return
        action = parts[1].strip()
        log("comando recebido: %s" % "|".join(parts[1:]))
        try:
            if action == "host":
                self.cmd_host(int(parts[2]))
            elif action == "join":
                self.cmd_join(parts[2].strip(), int(parts[3]))
            elif action == "stop":
                self.cmd_stop()
            elif action == "loaded":               # o jogo carregou o mundo recebido: pode apagar o arquivo
                self.mark_taken()
            elif action == "mundo_salvo":          # v94: o host entrou num mundo e salvou: este e o mundo a mandar
                self.host_salvo_t = time.time()
                self.last_save_scan = 0            # procura o save novo ja
                log("o host salvou ao entrar no mundo: este e o mundo que vai para o PC2")
            elif action == "purge":                # o jogo avisa: o PC2 saiu do mundo (voltou ao menu)
                self.flush_out()                   # v67: a ultima mensagem (ex.: "aceitei a batalha") sai antes
                self.cmd_stop()
                self.request_purge("o PC2 saiu do mundo")
            elif action == "batalha_servidor":     # v60: o host vai para uma batalha entre jogadores: abre o servidor
                cena = parts[3].strip() if len(parts) > 3 else ""
                if not re.match(r"^[a-z0-9_]+$", cena):
                    cena = "random_multi_plain_medium"
                self.flush_out()                   # v67: a resposta "ataque_r lutar" sai ANTES de abrir o servidor
                self.cmd_batalha_servidor(int(parts[2]) if len(parts) > 2 else 7240, cena)
            elif action == "batalha_parar":        # v60: a batalha acabou: fecha o servidor
                self.cmd_batalha_parar()
            elif action == "batalha_copia":        # v95: abre a copia de batalha (2a janela) no servidor <ip:porta>
                atraso = float(parts[3]) if len(parts) > 3 and re.match(r"^\d+(\.\d+)?$", parts[3].strip()) else 3.0
                self.cmd_batalha_copia(parts[2].strip(), atraso)
            elif action == "copia_fechar":         # v95: o mundo desistiu de esperar a copia: fecha
                self.copia_fechar("o jogo do mundo pediu")
            elif action == "voltar_menu":          # v68: a batalha acabou: clica em Anterior na tela do multiplayer
                if not hasattr(self, "auto"):
                    self.auto = AutoClique()
                # v73: continua clicando enquanto o jogo diz que ainda esta na tela do multiplayer ("1|...|a");
                # no menu principal o jogo tira o "|a" (a tela preta continua ate o mundo abrir)
                self.auto.comecar_voltar(
                    lambda: (lambda t: t.startswith("1") and t.endswith("|a"))((read_text(self.cobrir_path) or "0").strip()))
            elif action == "perfil_mp":            # v90: o jogo nao tem perfil de multiplayer (precisa para as batalhas)
                self.cmd_perfil_mp(parts[2].strip() if len(parts) > 2 else "criar")
            elif action == "auto_carregar":        # v66: voltando da batalha: clica sozinho em Carregar Jogo
                self.cmd_auto_carregar(parts[2].strip() if len(parts) > 2 else "host")
            elif action == "clip":
                txt = get_clipboard_text()
                if txt is None:
                    txt = ""
                txt = txt.strip().replace("\r", " ").replace("\n", " ")
                log("area de transferencia: %s" % txt[:60])
                write_text(self.clip_path, "%s|%s\r\n" % (parts[0], txt))
        except (IndexError, ValueError):
            self.set_state("error", "comando invalido")

    # ------------------------------------------------------------ v60: servidor da batalha entre jogadores
    # O servidor dedicado do WSE2 roda o mesmo modulo, com a missao multiplayer "coop_pvp". Os dois jogos saem do
    # mundo e conectam nele (porta UDP 7240, senha "coop"). Fecha quando o host volta da batalha.
    PVP_EXES = ("mb_warband_wse2_dedicated_x64.exe", "mb_warband_wse2_dedicated.exe")
    PVP_CFG = "coop_pvp_server.txt"

    def cmd_auto_carregar(self, papel):
        """host: o save mais recente (o salvamento feito antes da batalha); cliente: o mundo do host (WORLD_NAME)."""
        self.last_save_scan = 0
        self.scan_saves()
        if papel == "host":
            # v73: o mundo da batalha e o save mais recente do PC1 (o salvamento feito no mapa antes de sair);
            # o host usa sg00..sg07 (varios mundos no futuro); o sg08 e sempre o mundo recebido por quem conecta
            nome = self.newest_sig[0] if self.newest_sig else ""
            padrao = r"^sg0([0-7])\.sav$"
        else:
            nome = WORLD_NAME
            padrao = r"^sg0(8)\.sav$"
        m = re.match(padrao, nome.lower())
        if not m:
            log("clique automatico: save '%s' fora dos slots esperados; clique a mao" % nome)
            write_text(self.cobrir_path, "0\r\n")
            return
        log("clique automatico: o mundo da batalha e o %s" % nome)
        if not hasattr(self, "auto"):
            self.auto = AutoClique()
        # v75: so continua clicando enquanto o jogo ainda esta voltando (tela preta ligada)
        self.auto.comecar(int(m.group(1)),
                          lambda: (read_text(self.cobrir_path) or "0").strip().startswith("1"))

    def cmd_batalha_servidor(self, porta, cena="random_multi_plain_medium"):
        self.cmd_batalha_parar()
        exe = None
        for nome in self.PVP_EXES:
            if os.path.exists(os.path.join(self.game_dir, nome)):
                exe = nome
                break
        if not exe:
            log("batalha: nao achei o servidor dedicado do WSE2 em %s" % self.game_dir)
            write_text(self.battle_path, "servidor=erro\r\nmotivo=sem servidor dedicado\r\n")
            return
        # v61: "set_factions" (sem ele o servidor recusa o "start" com "Invalid factions"), sem senha (a conexao
        # automatica so funciona sem senha) e "set_max_players" com os dois numeros
        linhas = [
            "set_mission coop_pvp",
            "set_server_name coop_pvp",
            "set_port %d" % porta,
            "set_max_players 4 4",
            "set_add_to_game_servers_list 0",
            "set_factions 15 16",
            "add_map %s" % cena,                   # v65: cena pelo terreno onde o PC1 esta
            "set_map %s" % cena,
            "start",
        ]
        self.firewall_liberar(exe)
        write_text(os.path.join(self.game_dir, self.PVP_CFG), "\r\n".join(linhas) + "\r\n")
        # v89f: onde estao os dados da batalha (a pasta lua do modulo em uso: pode ser a da Oficina)
        write_text(os.path.join(self.game_dir, "coop_pvp_lua.txt"), os.path.join(self.lua_dir, "") + "\r\n")
        try:
            modulo = getattr(self, "game_module", None) or self.module_name     # v89e: o mesmo modulo do jogo
            modulo = self.modulo_do_servidor(modulo)                            # v91: Oficina -> juncao temporaria
            # v91b: o servidor dedicado IGNORA "-m"/"--module" e abre o modulo do registro (o ultimo escolhido no
            # launcher). Troca o registro so ate o servidor iniciar e depois devolve o valor de antes.
            self.registro_modulo(modulo)
            self.pvp_proc = subprocess.Popen([os.path.join(self.game_dir, exe), "-r", self.PVP_CFG, "--module", modulo],
                                             cwd=self.game_dir, creationflags=0x00000010)   # CREATE_NEW_CONSOLE
            log("batalha: servidor aberto (%s, porta %d, modulo %s)" % (exe, porta, modulo))
            write_text(self.battle_path, "servidor=rodando\r\nporta=%d\r\n" % porta)
        except (OSError, IOError) as e:
            self.pvp_proc = None
            log("batalha: nao consegui abrir o servidor: %s" % (e,))
            write_text(self.battle_path, "servidor=erro\r\nmotivo=%s\r\n" % (e,))

    def firewall_liberar(self, exe):
        # v61: libera o servidor da batalha no firewall do Windows (uma vez). Precisa do auxiliar aberto como
        # administrador; sem isso o proprio Windows mostra o aviso do firewall na 1a vez (clique em "Permitir").
        if getattr(self, "fw_feito", False):
            return
        self.fw_feito = True
        caminho = os.path.join(self.game_dir, exe)
        try:
            r = subprocess.call(["netsh", "advfirewall", "firewall", "add", "rule", "name=Warband COOP batalha",
                                 "dir=in", "action=allow", "program=%s" % caminho, "enable=yes", "profile=any"],
                                stdout=subprocess.PIPE, stderr=subprocess.PIPE, creationflags=0x08000000)
            if r == 0:
                log("batalha: firewall do Windows liberado para o servidor da batalha")
            else:
                log("batalha: nao consegui liberar o firewall sozinho (sem administrador); se o Windows perguntar, clique em Permitir")
        except (OSError, IOError):
            pass

    REG_CHAVE = r"Software\MountAndBladeWarbandKeys"

    def registro_modulo(self, modulo):
        """v91b: grava last_module_warband = modulo (para o servidor dedicado) e agenda a volta do valor antigo."""
        try:
            import _winreg as wr
            k = wr.OpenKey(wr.HKEY_CURRENT_USER, self.REG_CHAVE, 0, wr.KEY_READ | wr.KEY_WRITE)
            try:
                try:
                    antes = wr.QueryValueEx(k, "last_module_warband")[0]
                except WindowsError:
                    antes = None
                wr.SetValueEx(k, "last_module_warband", 0, wr.REG_SZ, modulo)
            finally:
                wr.CloseKey(k)
            if getattr(self, "reg_volta", None) is None:
                self.reg_volta = [antes, time.time() + 8.0]
            else:
                self.reg_volta[1] = time.time() + 8.0
            log("batalha: modulo do servidor no registro: %s (antes: %s)" % (modulo, antes))
        except Exception as e:
            log("batalha: nao consegui gravar o modulo do servidor no registro: %s" % (e,))

    def check_registro(self, agora_mesmo=False):
        """v91b: devolve o last_module_warband de antes (o servidor ja leu o registro ao iniciar)."""
        rv = getattr(self, "reg_volta", None)
        if rv is None or (not agora_mesmo and time.time() < rv[1]):
            return
        self.reg_volta = None
        if rv[0] is None:
            return
        try:
            import _winreg as wr
            k = wr.OpenKey(wr.HKEY_CURRENT_USER, self.REG_CHAVE, 0, wr.KEY_WRITE)
            try:
                wr.SetValueEx(k, "last_module_warband", 0, wr.REG_SZ, rv[0])
            finally:
                wr.CloseKey(k)
            log("batalha: registro do modulo devolvido: %s" % rv[0])
        except Exception as e:
            log("batalha: nao consegui devolver o registro do modulo: %s" % (e,))

    def modulo_do_servidor(self, modulo):
        """v91: o servidor dedicado do WSE2 nao conhece os modulos da Oficina ("X (Steam Workshop)"): ele abria
        outro modulo e o jogo de quem estava na Oficina mostrava "Este servidor esta executando um modulo diferente".
        v91b: o jogo chama o modulo da Oficina pelo titulo ("Warband Coop", o mesmo nome da pasta de saves). Cria
        Modules\\<titulo> apontando para a pasta da Oficina (juncao), so enquanto o servidor roda, e o servidor abre
        esse modulo."""
        if not re.search(r"\(Steam Workshop\)\s*$", modulo or "", re.I):
            return modulo
        lua = lua_do_modulo(self.game_dir, modulo)
        if not lua:
            log("batalha: nao achei a pasta da Oficina do modulo %s" % modulo)
            return modulo
        alvo = os.path.dirname(lua)
        modulo = re.sub(r"\s*\(Steam Workshop\)\s*$", "", modulo, flags=re.I).strip() or modulo
        link = os.path.join(self.game_dir, "Modules", modulo)
        if os.path.exists(link) and caminho_real(link) == os.path.normcase(os.path.abspath(link)):
            log("batalha: ja existe uma pasta de verdade Modules\\%s; o servidor vai usa-la" % modulo)
            return modulo
        if os.path.exists(link) and caminho_real(link) != caminho_real(alvo):
            self.remover_juncao_servidor()
        if not os.path.exists(link):
            try:
                r = subprocess.call('mklink /J "%s" "%s"' % (link, alvo), shell=True,
                                    stdout=subprocess.PIPE, stderr=subprocess.PIPE, creationflags=0x08000000)
            except OSError:
                r = -1
            if r != 0 or not os.path.exists(link):
                log("batalha: nao consegui criar a juncao %s -> %s" % (link, alvo))
                return modulo
            log("batalha: juncao para o servidor: %s -> %s" % (link, alvo))
        self.juncao_servidor = link
        return modulo

    def remover_juncao_servidor(self):
        """v91: tira as juncoes do servidor em Modules (so a ligacao; a pasta da Oficina fica intacta). Assim o
        launcher do WSE2 nao mostra o modulo repetido. v91b: qualquer juncao que aponte para a Oficina (48700),
        menos Modules\\warband_coop (essa e do coop_launcher)."""
        try:
            base = os.path.join(self.game_dir, "Modules")
            for nome in os.listdir(base):
                if nome.lower() == "warband_coop":
                    continue
                p = os.path.join(base, nome)
                real = caminho_real(p)
                if real == os.path.normcase(os.path.abspath(p)):
                    continue                      # pasta de verdade (nao e juncao): nao mexe
                if "\\workshop\\content\\48700\\" not in real.replace("/", "\\") + "\\":
                    continue                      # juncao de outra coisa: nao mexe
                os.rmdir(p)                       # numa juncao, apaga so a ligacao
                log("batalha: juncao do servidor removida: %s" % p)
        except (IOError, OSError) as e:
            log("batalha: nao consegui remover a juncao do servidor: %s" % (e,))
        self.juncao_servidor = None

    # ------------------------------------------------------------ v95: COPIA DE BATALHA
    # O jogo do mundo NAO sai mais do mundo para a batalha entre jogadores: ele fica parado num menu e o auxiliar abre
    # uma 2a copia do jogo (mesmo exe e modulo) que entra direto no servidor (--address). A copia avisa pelo arquivo
    # lua\coop_copia.txt ("batalha" ao entrar, "fim" ao acabar); o auxiliar fecha a copia e escreve "fechada" (ou
    # "erro|motivo": o jogo do mundo volta ao jeito antigo, saindo do mundo). COOP_COPIA=1 no ambiente da copia faz
    # o main.lua dela nao mexer em nada do coop (so a batalha).
    COPIA_ARQ = "coop_copia.txt"

    def copia_escrever(self, txt):
        write_text(os.path.join(self.lua_dir, self.COPIA_ARQ), txt + "\r\n")

    def copia_marca(self, ligar):
        """lua\\coop_copia_abrir.txt: so existe (com um numero) entre abrir a copia e o main.lua dela carregar."""
        write_text(os.path.join(self.lua_dir, "coop_copia_abrir.txt"), ("%d\r\n" % int(time.time())) if ligar else "")

    def copia_ler(self):
        return (read_text(os.path.join(self.lua_dir, self.COPIA_ARQ)) or "").strip()

    def cmd_batalha_copia(self, endereco, atraso):
        if not re.match(r"^[\w\.\-]+:\d+$", endereco or ""):
            log("copia de batalha: endereco invalido '%s'" % endereco)
            self.copia_escrever("erro|endereco invalido")
            return
        self.copia_fechar("outra batalha")
        self.copia = {"addr": endereco, "quando": time.time() + max(0.0, atraso), "proc": None, "t": time.time()}
        self.copia_escrever("abrindo")
        log("copia de batalha: vou abrir em %.0f s, no servidor %s" % (atraso, endereco))

    def copia_preparar(self):
        """Roda o coop_copia.ps1 (PowerShell 64 bits): libera o mutex do WSE2 e devolve exe e linha de comando."""
        ps = os.path.join(os.environ.get("SystemRoot", r"C:\Windows"), "Sysnative", "WindowsPowerShell", "v1.0",
                          "powershell.exe")
        if not os.path.exists(ps):           # auxiliar de 64 bits: o System32 ja e o de 64
            ps = os.path.join(os.environ.get("SystemRoot", r"C:\Windows"), "System32", "WindowsPowerShell", "v1.0",
                              "powershell.exe")
        script = os.path.join(os.path.dirname(os.path.abspath(__file__)), "coop_copia.ps1")
        p = subprocess.Popen([ps, "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File", script],
                             stdout=subprocess.PIPE, stderr=subprocess.PIPE, creationflags=0x08000000)
        out, err = p.communicate()
        if not isinstance(out, str):
            out = out.decode("mbcs", "replace")
        linha = [l for l in out.splitlines() if l.startswith("OK\t") or l.startswith("ERRO\t")]
        if not linha:
            return None, "sem resposta do coop_copia.ps1 (%s)" % (err or out or "").strip()[:200]
        partes = linha[-1].split("\t")
        if partes[0] != "OK" or len(partes) < 4:
            return None, partes[1] if len(partes) > 1 else "erro"
        return {"pid": int(partes[1]), "exe": partes[2], "cmd": partes[3]}, None

    def copia_abrir(self):
        c = self.copia
        info, erro = self.copia_preparar()
        if not info:
            log("copia de batalha: nao deu para preparar (%s)" % erro)
            self.copia_escrever("erro|%s" % erro)
            self.copia = None
            return
        exe = info["exe"] or ""
        if not os.path.exists(exe):
            log("copia de batalha: exe do jogo nao encontrado (%s)" % exe)
            self.copia_escrever("erro|exe do jogo nao encontrado")
            self.copia = None
            return
        # argumentos do jogo do mundo (o modulo certo, inclusive o da Oficina), sem o exe e sem conexao antiga
        cmd = info["cmd"] or ""
        m = re.match(r'^\s*("[^"]*"|\S+)\s*(.*)$', cmd)
        resto = m.group(2) if m else ""
        resto = re.sub(r'--(address|password)\s+("[^"]*"|\S+)', "", resto)
        resto = re.sub(r'--(no-intro|campaign)\b', "", resto).strip()
        if "--module" not in resto:
            resto = ('--module "%s" ' % self.meu_modulo()) + resto
        linha = '"%s" %s --no-intro --address %s' % (exe, resto, c["addr"])
        env = dict(os.environ)
        env["COOP_COPIA"] = "1"
        self.copia_marca(True)                 # o main.lua da copia ve a marca e so faz a batalha
        try:
            c["proc"] = subprocess.Popen(linha, cwd=os.path.dirname(exe), env=env)
            c["aberta_t"] = time.time()
            self.copia_escrever("abrindo")
            log("copia de batalha: aberta (pid %d): %s" % (c["proc"].pid, linha))
        except (OSError, IOError) as e:
            log("copia de batalha: nao consegui abrir: %s" % (e,))
            self.copia_marca(False)
            self.copia_escrever("erro|%s" % (e,))
            self.copia = None

    def copia_fechar(self, motivo):
        c = getattr(self, "copia", None)
        if not c:
            return
        p = c.get("proc")
        if p is not None and p.poll() is None:
            try:
                p.terminate()
                log("copia de batalha: fechada (%s)" % motivo)
            except OSError:
                pass
        self.copia = None
        self.copia_marca(False)
        self.copia_escrever("fechada")
        self.copia_frente_mundo()

    def copia_frente_mundo(self):
        """Depois da copia, o jogo do mundo volta para a frente."""
        try:
            if not hasattr(self, "auto"):
                self.auto = AutoClique()
            if not self.auto.ok_ctypes:
                return
            time.sleep(0.5)
            self.auto.hwnd = self.auto.achar_janela()
            if self.auto.hwnd:
                self.auto.trazer_frente()
        except Exception as e:
            log("copia de batalha: nao trouxe o mundo para a frente: %s" % (e,))

    def copia_tick(self):
        c = getattr(self, "copia", None)
        if not c:
            return
        now = time.time()
        p = c.get("proc")
        if p is None:
            if now >= c["quando"]:
                self.copia_abrir()
            return
        estado = self.copia_ler().split("|")[0]
        if now - c.get("aberta_t", now) > 60 and not c.get("marca_limpa"):
            c["marca_limpa"] = True                    # a copia ja leu (ou nunca vai ler): a marca nao fica para tras
            self.copia_marca(False)
        if p.poll() is not None:                       # a copia fechou (sozinha ou fechada pelo jogador)
            entrou = c.get("entrou") or estado in ("batalha", "fim")
            self.copia = None
            self.copia_marca(False)
            if not entrou and now - c.get("aberta_t", now) < 25:
                log("copia de batalha: fechou sozinha antes de entrar (codigo %s)" % p.returncode)
                self.copia_escrever("erro|a copia do jogo fechou sozinha")
            else:
                log("copia de batalha: terminou (codigo %s)" % p.returncode)
                self.copia_escrever("fechada")
            self.copia_frente_mundo()
            return
        if estado == "batalha" and not c.get("entrou"):
            c["entrou"] = True
            log("copia de batalha: entrou na batalha")
        if estado == "fim":
            c["fim_t"] = c.get("fim_t") or now
            if now - c["fim_t"] > 2.0:                 # a batalha acabou: fecha a copia (o mundo volta sozinho)
                self.copia_fechar("a batalha acabou")

    def cmd_batalha_parar(self):
        p = getattr(self, "pvp_proc", None)
        if p is not None and p.poll() is None:
            try:
                p.terminate()
                log("batalha: servidor fechado")
            except OSError:
                pass
            time.sleep(0.5)
        self.pvp_proc = None
        self.check_registro(agora_mesmo=True)
        self.remover_juncao_servidor()
        write_text(self.battle_path, "servidor=parado\r\n")

    def accept_if_any(self):
        r, _, _ = select.select([self.listener], [], [], TICK)
        if r:
            conn, addr = self.listener.accept()
            conn.settimeout(5.0)
            sem_atraso(conn)
            self.sock = conn
            self.buf = ""
            self.last_recv = time.time()
            self.last_sent = 0.0
            self.last_out = None        # reenvia a ultima mensagem do jogo (ex.: posicao atual)
            self.tx, self.sent_sig = None, None
            self.reset_taken()
            self.limpar_entrada()       # v94: a ultima mensagem da sessao anterior (outro mundo) nao vale mais
            log("conectado: %s" % (addr[0],))
            self.set_state("connected", "")

    def connect_if_due(self):
        if time.time() < self.next_connect:
            time.sleep(TICK)
            return
        self.next_connect = time.time() + 2.0
        try:
            s = socket.create_connection((self.ip, self.port), 3.0)
            s.settimeout(5.0)
            sem_atraso(s)
            self.sock = s
            self.buf = ""
            self.last_recv = time.time()
            self.last_sent = 0.0
            self.last_out = None        # reenvia a ultima mensagem do jogo (ex.: posicao atual)
            self.tx, self.sent_sig = None, None
            self.reset_taken()
            self.limpar_entrada()       # v94: a ultima mensagem da sessao anterior (outro mundo) nao vale mais
            log("conectado: %s" % self.target)
            self.limpar_falhas()
            self.set_state("connected", "")
        except Exception as e:
            log("sem resposta de %s (%s)" % (self.target, e))
            self.falhou_conectar(e)

    def tipo_ip(self, ip):
        """v135: local (este PC), meu (IP deste PC), rede (LAN ou VPN) ou internet; nome = nao e um IP."""
        m = re.match(r"^(\d+)\.(\d+)\.(\d+)\.(\d+)$", ip)
        if not m:
            return "local" if ip.lower() == "localhost" else "nome"
        a, b = int(m.group(1)), int(m.group(2))
        if a == 127:
            return "local"
        try:
            if ip in [i[4][0] for i in socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET)]:
                return "meu"
        except Exception:
            pass
        # 26.x = Radmin VPN, 25.x = Hamachi, 100.64-127.x = Tailscale, 169.254 = cabo direto
        if a in (10, 25, 26) or (a == 192 and b == 168) or (a == 172 and 16 <= b <= 31) or \
                (a == 100 and 64 <= b <= 127) or (a == 169 and b == 254):
            return "rede"
        return "internet"

    def falhou_conectar(self, e):
        """v135: antes a tela ficava em "Conectando em ..." para sempre e ninguem sabia o que conferir. Depois de 3
        tentativas (6 a 15 s) aparece o que olhar; o auxiliar continua tentando e o aviso some ao conectar/cancelar."""
        self.con_falhas = getattr(self, "con_falhas", 0) + 1
        if self.con_falhas < 3:
            return
        recusou = getattr(e, "errno", None) in (10061, 111)
        tipo = self.tipo_ip(self.ip)
        detalhe = "refused" if recusou else ("bad_name" if isinstance(e, socket.gaierror) else "no_answer")
        if self.detail != detalhe:
            self.set_state("connecting", detalhe)
        if getattr(self, "con_aviso", None) == (self.target, detalhe):
            return
        self.con_aviso = (self.target, detalhe)
        L = lambda pt, en, tr: txt_idioma(self.lua_dir, pt, en, tr)
        alvo = self.target
        if tipo in ("local", "meu"):
            ini = L(u"%s é o endereço do SEU PRÓPRIO PC. Digite o IP do PC do host.",
                    u"%s is the address of YOUR OWN PC. Type the IP of the host's PC.",
                    u"%s KENDİ bilgisayarınızın adresi. Host'un bilgisayarının IP adresini yazın.")
        elif detalhe == "bad_name":
            ini = L(u"\"%s\" não é um IP válido.", u"\"%s\" is not a valid IP.", u"\"%s\" geçerli bir IP değil.")
        elif recusou:
            ini = L(u"O PC %s respondeu, mas não há sala aberta nele: o host precisa clicar em \"Hospedar Jogo\" antes.",
                    u"The PC %s answered, but there is no lobby open on it: the host must click \"Host Game\" first.",
                    u"%s bilgisayarı yanıt verdi ama açık lobi yok: host önce \"Oyun Kur\" düğmesine basmalı.")
        else:
            ini = L(u"O host %s não responde.", u"The host %s does not answer.", u"Host %s yanıt vermiyor.")
        ini = ini % alvo
        if tipo == "internet":
            ini += L(u" Este é um IP de internet: use o IP da rede local (LAN) ou da VPN.",
                     u" This is an internet IP: use the local network (LAN) or VPN IP.",
                     u" Bu bir internet IP adresi: yerel ağ (LAN) veya VPN IP adresini kullanın.")
        fim = L(u" Confira se vocês dois estão na mesma rede local (LAN) ou na mesma VPN (Radmin, Hamachi), se o IP é o "
                u"do host e se o firewall do host não está bloqueando o jogo.",
                u" Check that you are both on the same local network (LAN) or the same VPN (Radmin, Hamachi), that the IP "
                u"is the host's and that the host's firewall is not blocking the game.",
                u" İkinizin de aynı yerel ağda (LAN) veya aynı VPN'de (Radmin, Hamachi) olduğunu, IP adresinin host'a ait "
                u"olduğunu ve host'un güvenlik duvarının oyunu engellemediğini kontrol edin.")
        if not getattr(self, "aviso", None):
            self.aviso = Aviso(self.achar_jogo)
        self.aviso_ate = None
        self.aviso.mostrar(ini + fim)
        log("conexao: aviso na tela (%s, IP %s)" % (detalhe, tipo))

    def limpar_falhas(self):
        self.con_falhas = 0
        if getattr(self, "con_aviso", None):
            self.con_aviso = None
            if getattr(self, "aviso", None):
                self.aviso.esconder()

    def send_line(self, line):
        try:
            self.sock.sendall(line + "\n")
            self.last_sent = time.time()
            return True
        except Exception as e:
            self.drop("erro ao enviar: %s" % (e,))
            return False

    # ------------------------------------------------------------ mundo do host -> cliente
    def limpar_entrada(self):
        """v94: zera coop_in.txt (a ultima mensagem recebida) ao comecar uma conexao nova."""
        try:
            write_text(self.in_path, "")
        except Exception:
            pass

    def observar_host(self):
        """v94: acompanha, pela ultima mensagem do jogo (coop_out.txt), se o host esta num mundo.
        "fim|" = o host saiu do mundo: o proximo mundo so e enviado depois do save de entrada dele."""
        now = time.time()
        if now - getattr(self, "obs_t", 0) < 0.5:
            return
        self.obs_t = now
        out = (read_text(self.out_path) or "").strip()
        if not hasattr(self, "obs_out_ini"):
            self.obs_out_ini = out           # sobra de quando o jogo foi aberto antes: nao prova nada
        if out == self.obs_out_ini or out == getattr(self, "obs_ult", None):
            return                           # so reage quando a mensagem MUDA (o "fim" fica no arquivo depois)
        self.obs_ult = out
        if out.startswith("fim|"):
            if getattr(self, "host_salvo_t", None) or getattr(self, "host_pos_t", None):
                log("o host saiu do mundo: o proximo mundo so vai ao PC2 depois do save de entrada")
            self.host_salvo_t, self.host_pos_t = None, None
        elif out.startswith("pos|") and getattr(self, "host_pos_t", None) is None:
            self.host_pos_t = now

    def host_mundo_pronto(self, mtime):
        """v94: o save mais recente e o do mundo em que o host esta (feito ao entrar)?"""
        now = time.time()
        salvo = getattr(self, "host_salvo_t", None)
        if salvo is not None:
            if mtime >= salvo - 15:
                return True
            return now - salvo > 10          # o save de entrada falhou: manda o que houver
        pos = getattr(self, "host_pos_t", None)
        return pos is not None and now - pos > 20   # jogo sem o comando (auxiliar reaberto no meio)

    def maybe_start_world_send(self):
        """Host: manda o save mais recente ao cliente quando ele mudou (e ja terminou de ser gravado)."""
        if self.mode != "host" or self.tx is not None or self.newest_sig is None or self.client_taken:
            return
        if self.newest_sig == self.sent_sig:
            return
        name, size, mtime = self.newest_sig
        if time.time() - mtime < 1.5:        # ainda esta sendo gravado (v78: 1,5 s; antes 4 s)
            return
        if not self.host_mundo_pronto(mtime):  # v94: so depois do save de entrada do host neste mundo
            return
        try:
            with open(os.path.join(self.save_dir, name), "rb") as f:
                data = f.read()
        except (IOError, OSError) as e:
            log("nao consegui ler %s: %s" % (name, e))
            return
        if len(data) != size:                # mudou durante a leitura: tenta depois
            return
        data = liberar_dados(data)
        # v78: o save vai COMPACTADO (zlib) em linhas "Z|"; o cliente descompacta ao terminar
        t0 = time.time()
        try:
            dados = zlib.compress(data, 6)
            tipo = "Z"
        except Exception as e:
            log("nao consegui compactar o mundo (%s); vai sem compactar" % (e,))
            dados, tipo = data, "F"
        total = (len(dados) + CHUNK - 1) // CHUNK
        self.tx = {"data": dados, "idx": 0, "total": max(1, total), "tipo": tipo, "t0": time.time()}
        self.sent_sig = self.newest_sig
        log("enviando o mundo do host (%s, %d bytes; compactado %d bytes em %.1f s)..." %
            (name, len(data), len(dados), time.time() - t0))

    def send_world_chunk(self):
        tx = self.tx
        i = tx["idx"]
        chunk = tx["data"][i * CHUNK:(i + 1) * CHUNK]
        line = "%s|%d|%d|%s" % (tx.get("tipo", "F"), i, tx["total"], base64.b64encode(chunk).decode("ascii"))
        if not self.send_line(line):
            return
        tx["idx"] = i + 1
        if tx["idx"] >= tx["total"]:
            log("mundo do host enviado (%.1f s)" % (time.time() - tx.get("t0", time.time())))
            self.tx = None

    def abort_rx(self):
        if self.rx_file is not None:
            try:
                self.rx_file["fh"].close()
                os.remove(self.rx_file["path"])
            except Exception:
                pass
            self.rx_file = None

    def receive_chunk(self, line):
        """Cliente: grava o mundo do host em coop_mundo.sav."""
        if self.world_taken:
            if not self.taken_logged:
                self.taken_logged = True
                log("este PC ja esta jogando o mundo: ignorando novo envio do host")
            return
        try:
            _, idx, total, payload = line.split("|", 3)
            idx, total = int(idx), int(total)
            raw = base64.b64decode(payload)
        except Exception as e:
            log("pedaco do mundo invalido: %s" % (e,))
            return
        try:
            if idx == 0:
                self.abort_rx()
                if not os.path.isdir(self.save_dir):
                    os.makedirs(self.save_dir)
                part = os.path.join(self.save_dir, WORLD_NAME + ".part")
                self.rx_file = {"fh": open(part, "wb"), "path": part, "got": 0,
                                "z": line.startswith("Z|"), "t0": time.time()}   # v78: Z = compactado (zlib)
                log("recebendo o mundo do host...")
            if self.rx_file is None:
                return
            self.rx_file["fh"].write(raw)
            self.rx_file["got"] += len(raw)
            if idx + 1 >= total:
                self.rx_file["fh"].close()
                final = os.path.join(self.save_dir, WORLD_NAME)
                if os.path.exists(final):
                    os.remove(final)
                tamanho = self.rx_file["got"]
                if self.rx_file.get("z"):
                    with open(self.rx_file["path"], "rb") as f:
                        dados = liberar_dados(zlib.decompress(f.read()))
                    with open(final, "wb") as f:
                        f.write(dados)
                    try:                          # v130: o antivirus/indexador segura o .part por um instante: o mundo
                        os.remove(self.rx_file["path"])       # ja foi gravado inteiro, nao e falha (era descartado)
                    except (IOError, OSError) as e:
                        log("nao consegui apagar o temporario agora (%s); fica para a proxima" % (e,))
                    tamanho = len(dados)
                else:
                    os.rename(self.rx_file["path"], final)
                log("mundo do host recebido: %d bytes (%d pela rede, %.1f s) -> %s" %
                    (tamanho, self.rx_file["got"], time.time() - self.rx_file["t0"], final))
                self.mark_world_received(tamanho)
                self.purge_pending = False            # chegou um mundo novo: nada de apagar o que acabou de chegar
                self.rx_file = None
                self.last_save_scan = 0.0       # atualiza a contagem de saves na hora
        except (IOError, OSError, zlib.error) as e:
            log("erro ao gravar o mundo do host: %s" % (e,))
            self.abort_rx()
            if not isinstance(e, zlib.error):
                self.avisar_pasta_bloqueada()

    def avisar_pasta_bloqueada(self):
        """v116d: o mundo do host chegou, mas nao deu para gravar na pasta de saves (relato: Documentos no OneDrive
        com nome em russo; ate a pasta coop_backup falhou com "arquivo nao encontrado" numa pasta que existe = o
        Windows (Acesso controlado a pastas / antivirus) nao deixa o auxiliar gravar em Documentos). Antes o jogador
        so via "nao conecta". Agora o motivo aparece na tela do coop (state=error; o texto vai em ASCII)."""
        exe = os.path.basename(sys.executable or "python.exe")
        msg = txt_idioma(self.lua_dir,
                         u"o Windows nao deixou gravar o mundo em Documentos. Libere " + exe + u" (pasta coop_tools\\python27) em "
                         u"Seguranca do Windows > Protecao contra ransomware > Acesso controlado a pastas, ou no antivirus.",
                         u"Windows blocked saving the world in Documents. Allow " + exe + u" (coop_tools\\python27 folder) in "
                         u"Windows Security > Ransomware protection > Controlled folder access, or in your antivirus.",
                         u"Windows dunyayi Belgeler'e kaydetmeyi engelledi. " + exe + u" (coop_tools\\python27) programina "
                         u"Windows Guvenligi > Fidye yazilimi korumasi > Denetimli klasor erisimi veya antivirus ile izin verin.")
        log("AVISO: %s (pasta: %r)" % (msg, self.save_dir))
        self.set_state("error", msg.encode("ascii", "replace"))

    def achar_jogo(self):
        """Janela do jogo (procura de novo a cada 1 s; a procura passa por todas as janelas)."""
        now = time.time()
        if now - self.janela_t > 1.0:
            self.janela_t = now
            try:
                if not hasattr(self, "auto"):
                    self.auto = AutoClique()
                self.janela_jogo = self.auto.achar_janela() if self.auto.ok_ctypes else None
            except Exception:
                self.janela_jogo = None
        return self.janela_jogo

    def check_cobrir(self):
        """v67: le coop_cobrir.txt (1 = cobrir, 0 = descobrir 1,5 s depois); no maximo 3 min ligada."""
        now = time.time()
        if now - self.cobrir_t < 0.1:
            return
        self.cobrir_t = now
        t = (read_text(self.cobrir_path) or "0").strip()
        quer = t.startswith("1")
        if quer:
            if self.cobertura is None:
                self.cobertura = Cobertura(self.achar_jogo)
                AutoClique.cobertura = self.cobertura                    # v73: os cliques do auxiliar passam
            # v68: "1|texto" troca o texto. v73: "1|texto|a" = ainda na tela do multiplayer (clicar em Anterior)
            partes = t.split("|")
            txt = partes[1].strip() if len(partes) > 1 else ""
            try:
                txt = texto_arquivo(txt)                                  # v114: UTF-8 (turco)
            except Exception:
                txt = u""
            self.cobertura.TEXTO = txt or Cobertura.TEXTO
            # v88: "|n:aviso" = aviso pequeno no canto inferior esquerdo (sem ele, nenhum aviso)
            nota = u""
            for p in partes[2:]:
                if p.startswith("n:"):
                    nota = p[2:].strip()
                    try:
                        nota = texto_arquivo(nota)
                    except Exception:
                        nota = u""
            self.cobertura.NOTA = nota
            if not self.cobertura.quer:
                self.cobrir_ate = now + 180
                self.cobertura.quer = True
            self.cobrir_off = None
            # v92: "|b" = indo para a batalha. Se a batalha nao abrir em 45 s, a tela preta sai: atras dela pode estar
            # uma caixa do jogo (falha de conexao, modulo diferente...) que o jogador precisa ver e responder.
            if "b" in [p.strip() for p in partes[2:]]:
                if getattr(self, "cobrir_b_desde", None) is None:
                    self.cobrir_b_desde = now
                elif now - self.cobrir_b_desde > 45:
                    self.cobrir_b_desde = None
                    log("tela preta: a batalha nao abriu em 45 s; desligando para o jogador ver o jogo")
                    write_text(self.cobrir_path, "0\r\n")
                    self.cobertura.quer = False
                    self.avisar_por(25, txt_idioma(self.lua_dir,
                                    u"A batalha não abriu. Se o jogo mostrar uma mensagem, responda a ela; se precisar, "
                                    u"volte ao menu principal e carregue o mundo de novo.",
                                    u"The battle did not open. If the game shows a message, answer it; if needed, "
                                    u"go back to the main menu and load the world again.",
                                    u"Savaş açılmadı. Oyun bir mesaj gösterirse cevaplayın; gerekirse ana menüye dönüp "
                                    u"dünyayı yeniden yükleyin."))
                    return
            else:
                self.cobrir_b_desde = None
            if now > self.cobrir_ate:
                log("tela preta: 3 min ligada; desligando")
                write_text(self.cobrir_path, "0\r\n")
                self.cobertura.quer = False
        elif self.cobertura is not None and self.cobertura.quer:
            self.cobrir_b_desde = None
            if self.cobrir_off is None:
                self.cobrir_off = now + 1.5            # a tela preta da missao ja assumiu: sai depois dela
            elif now >= self.cobrir_off:
                self.cobertura.quer = False
                self.cobrir_off = None

    def flush_out(self):
        """v67: manda agora a mensagem do jogo (coop_out.txt) se ela mudou e ainda nao foi enviada."""
        if self.sock is None:
            return
        out = read_text(self.out_path)
        if out is None:
            return
        out = out.strip()
        if out and out != self.last_out:
            if self.mode == "host":
                self.extras.de_msg(1, out.replace("\n", " "))
            if self.send_line("M|" + out.replace("\n", " ")):
                self.last_out = out
                log("enviado (antes do comando): %s" % out)

    def dl_contar(self, i):
        """v96: conta as mensagens do duelo (0 = enviadas, 1 = recebidas) e anota no log a cada 10 s."""
        self.dl_n[i] += 1
        agora = time.time()
        if agora - getattr(self, "dl_log_t", 0) >= 10.0:
            if getattr(self, "dl_log_t", 0):
                log("duelo: %d mensagens enviadas e %d recebidas nos ultimos %.0f s" %
                    (self.dl_n[0], self.dl_n[1], agora - self.dl_log_t))
            self.dl_log_t, self.dl_n = agora, [0, 0]

    def duelo_ativo(self):
        """v96: duelo na mesma janela em andamento (mensagem B nos ultimos 5 s): o laco roda mais rapido."""
        return time.time() - self.dl_t < 5.0

    def pump(self):
        r, _, _ = select.select([self.sock], [], [], 0.008 if self.duelo_ativo() else TICK)
        if r:
            try:
                data = self.sock.recv(65536)
            except Exception as e:
                self.drop("o outro lado fechou (%s)" % (e,), "host_closed")
                return
            if not data:
                self.drop("o outro lado fechou", "host_closed")
                return
            self.last_recv = time.time()
            self.buf += data
            while "\n" in self.buf:
                line, self.buf = self.buf.split("\n", 1)
                line = line.strip()
                if line.startswith("F|") or line.startswith("Z|"):
                    self.receive_chunk(line)
                elif line == "T":
                    self.client_taken = True
                    self.tx = None
                    log("o outro jogador ja carregou o mundo: nao vou reenviar")
                elif line.startswith("B|"):                    # v96: duelo na mesma janela
                    self.dl_seq += 1
                    write_text(self.dl_in_path, "%d|%s\r\n" % (self.dl_seq, line[2:]))
                    self.dl_t = time.time()
                    self.dl_contar(1)
                elif line.startswith("S|"):
                    if self.mode == "host":
                        self.extras.de_snapshot(2, line[2:])
                    self.snap_seq += 1
                    write_text(self.snap_in_path, "%d|%s\r\n" % (self.snap_seq, line[2:]))
                elif line.startswith("M|"):
                    self.in_seq += 1
                    msg = line[2:]
                    if self.mode == "host":
                        self.extras.de_msg(2, msg)
                        msg = self.extras.pedidos(msg, 1)
                    elif msg.startswith("fim|"):
                        self.extras.clear_extra_events()
                    write_text(self.in_path, "%d|%s\r\n" % (self.in_seq, msg))
                    log("recebido: %s" % line[2:])
                elif self.mode == "join" and self.extras.cliente_linha(line):
                    if self.sock is None:
                        return
                elif line.startswith("D|"):                    # v90: modulo do jogo do outro jogador
                    novo = line[2:].strip()
                    if novo != getattr(self, "peer_module", None):
                        self.peer_module = novo
                        log("modulo do outro jogador: %s" % novo)
                elif line.startswith("V|"):                    # v117: versao do mod do outro jogador
                    novo = line[2:].strip()
                    if novo != getattr(self, "peer_versao", None):
                        self.peer_versao = novo
                        log("versao do mod do outro jogador: %s (a minha: %s)" % (novo, self.minha_versao()))
        if self.sock is not None:
            # v90: manda o meu modulo (de novo a cada conexao nova ou quando muda): os dois jogos precisam estar no
            # MESMO modulo para a batalha (o servidor usa o modulo do host; senao o jogo pergunta se quer trocar)
            meu = self.meu_modulo()
            if getattr(self, "mod_sock", None) is not self.sock or getattr(self, "mod_enviado", None) != meu:
                if getattr(self, "mod_sock", None) is not self.sock:
                    self.peer_module = None
                    self.peer_versao = None                # v117: o outro manda de novo (ou e de antes da v117)
                    self.versao_t0 = time.time()
                if self.send_line("D|" + meu):
                    self.mod_sock, self.mod_enviado = self.sock, meu
                    self.send_line("V|" + self.minha_versao())
        if self.sock is not None and self.mode == "host":
            self.extras.tick()
        if self.sock is not None:
            self.maybe_start_world_send()
            # v78: varios pedacos por volta (ate ~0,2 s), nao 1 a cada 0,05 s (era o limite de ~650 KB/s)
            t0 = time.time()
            while self.tx is not None and self.sock is not None and time.time() - t0 < 0.2:
                self.send_world_chunk()
        if self.sock is not None and time.time() - self.last_sent > HEARTBEAT:
            self.send_line("H")
        if self.sock is not None and time.time() - self.last_recv > TIMEOUT:
            self.drop("sem resposta do outro lado", "lost")
            return
        if self.sock is not None:
            snap = read_text(self.snap_out_path)
            if snap is not None:
                snap = snap.strip()
                if snap and snap != self.last_snap_out:
                    if self.mode == "host":
                        self.extras.de_snapshot(1, snap.replace("\n", " "))
                    if self.send_line("S|" + snap.replace("\n", " ")):
                        self.last_snap_out = snap
        if self.sock is not None:
            dl = read_text(self.dl_out_path)
            if dl is not None:
                dl = dl.strip()
                if dl and dl != self.last_dl_out and dl.endswith("#"):
                    if self.send_line("B|" + dl.replace("\n", " ")):
                        self.last_dl_out = dl
                        self.dl_t = time.time()
                        self.dl_contar(0)
                elif not dl:
                    self.last_dl_out = ""
        if self.sock is not None:
            out = read_text(self.out_path)
            if out is not None:
                out = out.strip()
                if out and out != self.last_out:
                    msg = out.replace("\n", " ")
                    if self.mode == "host":
                        self.extras.de_msg(1, msg)
                        msg = self.extras.pedidos(msg, 2)
                    if self.send_line("M|" + msg):
                        self.last_out = out
                        log("enviado: %s" % out)

    # ------------------------------------------------------------ laco principal
    def run(self):
        self.set_state("idle", "")
        self.remover_juncao_servidor()            # v91: sobra de uma batalha anterior (auxiliar fechado no meio)
        self.copia_marca(False)                   # v95: marca da copia de batalha que sobrou
        self.check_game(first=True)
        log("pronto. Aguardando comandos do jogo...")
        while True:
            if self.sock is not None and self.duelo_ativo():
                # v97: duelo na mesma janela: o laco so cuida da conexao (as outras checagens deixavam o auxiliar
                # mandar 2 a 6 mensagens por segundo em vez de 20). Comandos e estado a cada 0,5 s.
                self.pump()
                agora = time.time()
                if agora - getattr(self, "dl_lento_t", 0) >= 0.5:
                    self.dl_lento_t = agora
                    self.check_command()
                    self.write_status()
                    if self.deve_sair():
                        return
                continue
            self.check_command()
            if hasattr(self, "auto"):
                self.auto.tick()                  # v66: clique automatico em Carregar Jogo (passo a passo)
            self.check_cobrir()                   # v67: tela preta por cima do jogo (indo para a batalha)
            self.check_perfil()                   # v90: perfil de multiplayer criado -> aviso "volte ao menu"
            self.check_modulos()                  # v90: os dois jogos no mesmo modulo (senao a batalha trava)
            self.check_versao()                   # v117: e na mesma versao do mod
            self.check_registro()                 # v91b: devolve o modulo do registro depois que o servidor abriu
            self.check_aviso_tempo()              # v92: aviso temporario (batalha que nao abriu)
            self.observar_host()                  # v94: o host saiu do mundo -> espera o save de entrada do proximo
            self.copia_tick()                     # v95: copia de batalha (abrir, acompanhar, fechar)
            self.try_purge()
            self.guardar_save_local()             # v72: PC2 salvou por cima do mundo recebido -> fora da lista
            self.backup_dados()                   # v78: copia do personagem do PC2 fora da pasta do mod
            self.check_game()
            self.sync_idioma()                    # v89: idioma do jogo -> lua\coop_idioma.txt
            if self.mode == "host" and self.listener is not None:
                if self.sock is None:
                    self.accept_if_any()
                else:
                    self.pump()
            elif self.mode == "join":
                if self.sock is None:
                    self.connect_if_due()
                else:
                    self.pump()
            else:
                time.sleep(TICK)
            self.write_status()
            if self.deve_sair():                  # v89: aberto pelo coop_launcher
                return


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--luadir", required=True)
    ap.add_argument("--savedir", default=None, help="pasta de saves (se nao for a padrao em Documentos)")
    ap.add_argument("--gamedir", default=None, help="v89: pasta do jogo (o coop_launcher informa)")
    ap.add_argument("--sair-com-jogo", dest="sair_com_jogo", action="store_true",
                    help="v89: encerra quando o jogo fecha (usado pelo coop_launcher)")
    ap.add_argument("--relancado", action="store_true",
                    help="v89f: ja foi relancado com a pasta lua do modulo do jogo (nao relanca de novo)")
    a = ap.parse_args()
    ARGS[0] = a
    luadir = os.path.abspath(a.luadir)
    if not os.path.isdir(luadir):
        log("A pasta lua nao existe: %s" % luadir)
        sys.exit(1)
    # v89: so um auxiliar por vez (o launcher pode ser aberto de novo com o auxiliar ainda rodando)
    try:
        import ctypes
        k32 = ctypes.windll.kernel32
        k32.CreateMutexW.restype = ctypes.c_void_p
        # v115: COOP_TESTE_INSTANCIA = teste com 2 jogos no mesmo PC (um auxiliar para cada)
        _mutex = k32.CreateMutexW(None, False, u"Local\\coop_helper_warband_coop" + os.environ.get("COOP_TESTE_INSTANCIA", ""))
        MUTEX[0] = _mutex                          # v89f: solto antes de relancar com outra pasta lua
        if k32.GetLastError() == 183:              # ERROR_ALREADY_EXISTS
            log("ja existe um auxiliar aberto: este fecha")
            sys.exit(0)
    except Exception as e:
        log("nao consegui conferir se ja ha outro auxiliar: %s" % (e,))
    # v89b: titulo da janela (o coop_launcher abre o auxiliar minimizado na barra de tarefas)
    try:
        titulo = txt_idioma(luadir, u"Warband Coop - auxiliar (deixe esta janela aberta enquanto joga)",
                            u"Warband Coop - helper (keep this window open while playing)",
                            u"Warband Coop - yardımcı (oynarken bu pencereyi açık tutun)")
        ctypes.windll.kernel32.SetConsoleTitleW(titulo)
        log(txt_idioma(luadir, "Deixe esta janela aberta enquanto joga; ela fecha sozinha junto com o jogo.",
                       "Keep this window open while you play; it closes by itself with the game.",
                       "Oynarken bu pencereyi acik tutun; oyunla birlikte kendiliginden kapanir."))
    except Exception:
        pass
    log("pasta lua: %s" % luadir)
    h = Helper(luadir, a.savedir, a.gamedir, a.sair_com_jogo)
    try:
        h.run()
    except KeyboardInterrupt:
        log("encerrado")
    finally:
        h.close_all()
        write_text(h.status_path, "state=stopped\r\nrole=idle\r\npeer=0\r\ntarget=\r\ndetail=\r\nbeat=0\r\n")


if __name__ == "__main__":
    main()

# -*- coding: ascii -*-
# coop_launcher (v113, em Python): abre o auxiliar do coop e o launcher do WSE2, para jogar o warband_coop.
# Substitui o coop_launcher.exe, que o Controle Inteligente de Aplicativos do Windows 11 bloqueia (exe novo sem
# assinatura). Roda no Python 2.7 portatil do mod (coop_tools\python27\pythonw.exe), sem Tkinter: a janela e feita
# direto com a API do Windows (ctypes).
# - Funciona com o mod em Modules\warband_coop ou na pasta da Oficina Steam; cada um usa so a propria pasta
#   (o da Oficina abre o modulo "Warband Coop (Steam Workshop)" e nao toca em Modules).
# - Idioma do mod (portugues / ingles / turco) gravado em lua\coop_idioma.txt (botao de idioma com a lista).
# - Abre o auxiliar e o WSE2 FORA deste processo (WMI pelo PowerShell), com o ambiente do Windows: sem as variaveis
#   da Steam de um "jogo nao-Steam", o WSE2 continua se registrando como o Mount & Blade: Warband.
# Abrir: coop_launcher.bat (pasta do mod) ou  python27\pythonw.exe -S coop_launcher.pyw
import os, sys, re, time, base64, ctypes, _winreg
from ctypes import wintypes as W

MODULO = u"warband_coop"
MODULO_OFICINA = u"Warband Coop (Steam Workshop)"

k32 = ctypes.windll.kernel32
u32 = ctypes.windll.user32
g32 = ctypes.windll.gdi32
s32 = ctypes.windll.shell32

def _u(s):
    if isinstance(s, unicode): return s
    try: return s.decode("mbcs")
    except Exception: return s.decode("latin-1")

TOOLS = os.path.dirname(os.path.abspath(_u(__file__)))
MOD = os.path.dirname(TOOLS).rstrip(u"\\")
LOG = os.path.join(TOOLS, u"coop_launcher_log.txt")
PYDIR = os.path.join(TOOLS, u"python27")

def log(s):
    try:
        f = open(LOG, "ab")
        f.write((time.strftime("%H:%M:%S") + " " + _u(s) + u"\r\n").encode("utf-8"))
        f.close()
    except Exception:
        pass

# ------------------------------------------------------------------ processos (CreateProcessW: caminhos unicode)
class STARTUPINFOW(ctypes.Structure):
    _fields_ = [("cb", W.DWORD), ("lpReserved", W.LPWSTR), ("lpDesktop", W.LPWSTR), ("lpTitle", W.LPWSTR),
                ("dwX", W.DWORD), ("dwY", W.DWORD), ("dwXSize", W.DWORD), ("dwYSize", W.DWORD),
                ("dwXCountChars", W.DWORD), ("dwYCountChars", W.DWORD), ("dwFillAttribute", W.DWORD),
                ("dwFlags", W.DWORD), ("wShowWindow", W.WORD), ("cbReserved2", W.WORD), ("lpReserved2", ctypes.c_void_p),
                ("hStdInput", W.HANDLE), ("hStdOutput", W.HANDLE), ("hStdError", W.HANDLE)]

class PROCESS_INFORMATION(ctypes.Structure):
    _fields_ = [("hProcess", W.HANDLE), ("hThread", W.HANDLE), ("dwProcessId", W.DWORD), ("dwThreadId", W.DWORD)]

k32.CreateProcessW.argtypes = [W.LPCWSTR, W.LPWSTR, ctypes.c_void_p, ctypes.c_void_p, W.BOOL, W.DWORD,
                               ctypes.c_void_p, W.LPCWSTR, ctypes.POINTER(STARTUPINFOW),
                               ctypes.POINTER(PROCESS_INFORMATION)]
k32.CreateProcessW.restype = W.BOOL
k32.WaitForSingleObject.argtypes = [W.HANDLE, W.DWORD]
k32.GetExitCodeProcess.argtypes = [W.HANDLE, ctypes.POINTER(W.DWORD)]
k32.TerminateProcess.argtypes = [W.HANDLE, W.UINT]
k32.CloseHandle.argtypes = [W.HANDLE]
k32.GetEnvironmentStringsW.restype = ctypes.c_void_p
k32.FreeEnvironmentStringsW.argtypes = [ctypes.c_void_p]

CREATE_NEW_CONSOLE = 0x10
CREATE_UNICODE_ENVIRONMENT = 0x400
CREATE_BREAKAWAY_FROM_JOB = 0x01000000
CREATE_NO_WINDOW = 0x08000000
VARS_STEAM = ("STEAMAPPID", "STEAMGAMEID", "STEAMOVERLAYGAMEID", "STEAMCLIENTLAUNCH", "STEAMENV",
              "STEAMNOOVERLAYUIDRAWING")

def ambiente(tirar=(), por=None):
    """bloco de ambiente unicode do processo, sem as variaveis 'tirar' e com as de 'por'"""
    p = k32.GetEnvironmentStringsW()
    base, itens = p, []
    while True:
        s = ctypes.wstring_at(p)
        if not s: break
        itens.append(s)
        p += (len(s) + 1) * 2
    k32.FreeEnvironmentStringsW(base)
    tirar = set(t.upper() for t in tirar) | set(k.upper() for k in (por or {}))
    saida = [s for s in itens if s.split(u"=", 1)[0].upper() not in tirar or s.startswith(u"=")]
    for k, v in (por or {}).items():
        saida.append(k + u"=" + v)
    return ctypes.create_unicode_buffer(u"\0".join(saida) + u"\0\0")

def criar_processo(linha, pasta, flags=0, mostrar=None, env=None, esperar=None):
    """CreateProcessW. esperar=None: nao espera (devolve True); esperar=ms: devolve o codigo de saida (None se estourou)"""
    si = STARTUPINFOW()
    si.cb = ctypes.sizeof(si)
    if mostrar is not None:
        si.dwFlags = 1                                       # STARTF_USESHOWWINDOW
        si.wShowWindow = mostrar
    pi = PROCESS_INFORMATION()
    buf = ctypes.create_unicode_buffer(linha)
    if env is not None: flags |= CREATE_UNICODE_ENVIRONMENT
    ok = k32.CreateProcessW(None, buf, None, None, False, flags, env, pasta, ctypes.byref(si), ctypes.byref(pi))
    if not ok:
        raise ctypes.WinError()
    try:
        if esperar is None:
            return True
        if k32.WaitForSingleObject(pi.hProcess, esperar) != 0:
            k32.TerminateProcess(pi.hProcess, 1)
            return None
        cod = W.DWORD()
        k32.GetExitCodeProcess(pi.hProcess, ctypes.byref(cod))
        return cod.value
    finally:
        k32.CloseHandle(pi.hThread)
        k32.CloseHandle(pi.hProcess)

def q(s):
    return u'"' + s + u'"'

def sys_dir(*partes):
    raiz = _u(os.environ.get("SystemRoot") or "C:\\Windows")
    return os.path.join(raiz, *partes)

def criar(linha, pasta, mostrar=1):
    """Cria o processo pelo WMI (pelo PowerShell): ele nasce fora deste launcher (nao fica preso a ele nem a Steam) e
    com o ambiente do Windows, sem SteamAppId/SteamGameId do atalho nao-Steam. Se o WMI falhar, abre direto, tirando
    essas variaveis."""
    def ps(s): return u"'" + s.replace(u"'", u"''") + u"'"
    script = (u"$ErrorActionPreference='Stop';"
              u"$s=New-CimInstance -ClassName Win32_ProcessStartup -ClientOnly -Property @{ShowWindow=[uint16]%d};"
              u"$r=Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments "
              u"@{CommandLine=%s;CurrentDirectory=%s;ProcessStartupInformation=$s};"
              u"if($r -eq $null){exit 99};exit [int]$r.ReturnValue") % (mostrar, ps(linha), ps(pasta))
    cod = None
    try:
        enc = _u(base64.b64encode(script.encode("utf-16-le")))
        psexe = sys_dir(u"System32", u"WindowsPowerShell", u"v1.0", u"powershell.exe")
        cmd = q(psexe) + u" -NoProfile -NonInteractive -ExecutionPolicy Bypass -EncodedCommand " + enc
        cod = criar_processo(cmd, pasta, CREATE_NO_WINDOW, mostrar=0, esperar=30000)
        log(u"WMI Create (%s): %s" % (cod, linha))
        if cod == 0:
            return True
    except Exception as e:
        log(u"WMI falhou: %s" % e)
    env = ambiente(tirar=VARS_STEAM)
    flags = CREATE_NEW_CONSOLE if mostrar == 7 else 0
    for extra in (CREATE_BREAKAWAY_FROM_JOB, 0):
        try:
            criar_processo(linha, pasta, flags | extra, mostrar=mostrar, env=env)
            log(u"aberto direto: " + linha)
            return True
        except Exception as e:
            log(u"nao consegui abrir (%s): %s" % (hex(extra), e))
    return False

class PROCESSENTRY32W(ctypes.Structure):
    _fields_ = [("dwSize", W.DWORD), ("cntUsage", W.DWORD), ("th32ProcessID", W.DWORD),
                ("th32DefaultHeapID", ctypes.c_size_t), ("th32ModuleID", W.DWORD), ("cntThreads", W.DWORD),
                ("th32ParentProcessID", W.DWORD), ("pcPriClassBase", W.LONG), ("dwFlags", W.DWORD),
                ("szExeFile", W.WCHAR * 260)]

k32.CreateToolhelp32Snapshot.restype = W.HANDLE
k32.Process32FirstW.argtypes = [W.HANDLE, ctypes.POINTER(PROCESSENTRY32W)]
k32.Process32NextW.argtypes = [W.HANDLE, ctypes.POINTER(PROCESSENTRY32W)]

def processo_aberto(nomes):
    nomes = set(n.lower() for n in nomes)
    h = k32.CreateToolhelp32Snapshot(2, 0)
    if not h or h == W.HANDLE(-1).value: return False
    try:
        e = PROCESSENTRY32W()
        e.dwSize = ctypes.sizeof(e)
        ok = k32.Process32FirstW(h, ctypes.byref(e))
        while ok:
            if e.szExeFile.lower() in nomes: return True
            ok = k32.Process32NextW(h, ctypes.byref(e))
    finally:
        k32.CloseHandle(h)
    return False

class SHELLEXECUTEINFOW(ctypes.Structure):
    _fields_ = [("cbSize", W.DWORD), ("fMask", W.ULONG), ("hwnd", W.HWND), ("lpVerb", W.LPCWSTR),
                ("lpFile", W.LPCWSTR), ("lpParameters", W.LPCWSTR), ("lpDirectory", W.LPCWSTR), ("nShow", ctypes.c_int),
                ("hInstApp", W.HINSTANCE), ("lpIDList", ctypes.c_void_p), ("lpClass", W.LPCWSTR),
                ("hkeyClass", W.HKEY), ("dwHotKey", W.DWORD), ("hIcon", W.HANDLE), ("hProcess", W.HANDLE)]

def executar_admin(exe, args):
    sei = SHELLEXECUTEINFOW()
    sei.cbSize = ctypes.sizeof(sei)
    sei.fMask = 0x40                                         # SEE_MASK_NOCLOSEPROCESS
    sei.lpVerb, sei.lpFile, sei.lpParameters, sei.nShow = u"runas", exe, args, 1
    if not s32.ShellExecuteExW(ctypes.byref(sei)):
        raise ctypes.WinError()
    if sei.hProcess:
        k32.WaitForSingleObject(sei.hProcess, 0xFFFFFFFF)
        k32.CloseHandle(sei.hProcess)

# ------------------------------------------------------------------ atalho (.lnk) com o icone do coop
# O coop_launcher.exe (copia identica do pythonw.exe) nao pode ter icone proprio: mudar o arquivo muda o hash e o
# Windows volta a bloquear. O icone vai no ATALHO <mod>\coop_launcher.lnk (refeito a cada abertura, com os caminhos
# deste PC) e na janela.
class GUID(ctypes.Structure):
    _fields_ = [("a", W.DWORD), ("b", W.WORD), ("c", W.WORD), ("d", ctypes.c_ubyte * 8)]

def _guid(s):
    g = GUID()
    ctypes.oledll.ole32.CLSIDFromString(ctypes.c_wchar_p(s), ctypes.byref(g))
    return g

def _metodo(obj, indice, *tipos):
    vtbl = ctypes.cast(obj, ctypes.POINTER(ctypes.POINTER(ctypes.c_void_p))).contents
    return ctypes.WINFUNCTYPE(ctypes.HRESULT, ctypes.c_void_p, *tipos)(vtbl[indice])

def criar_atalho(lnk, alvo, pasta, icone, lnk_final=None, descricao=u"Warband Coop"):
    """lnk_final: onde o atalho vai ficar de verdade (o caminho relativo guardado e a partir dele)"""
    ole = ctypes.oledll.ole32
    try: ole.CoInitialize(None)
    except Exception: pass
    sl = ctypes.c_void_p()
    ole.CoCreateInstance(ctypes.byref(_guid(u"{00021401-0000-0000-C000-000000000046}")), None, 1,
                         ctypes.byref(_guid(u"{000214F9-0000-0000-C000-000000000046}")), ctypes.byref(sl))
    pf = ctypes.c_void_p()
    try:
        _metodo(sl, 20, W.LPCWSTR)(sl, alvo)                             # IShellLinkW::SetPath
        _metodo(sl, 9, W.LPCWSTR)(sl, pasta)                             # SetWorkingDirectory
        _metodo(sl, 7, W.LPCWSTR)(sl, descricao)                         # SetDescription
        _metodo(sl, 17, W.LPCWSTR, ctypes.c_int)(sl, icone, 0)           # SetIconLocation
        _metodo(sl, 18, W.LPCWSTR, W.DWORD)(sl, lnk_final or lnk, 0)    # SetRelativePath (o .lnk anda junto do mod)
        # sem rastreamento de link nem LinkInfo: senao, com o alvo ausente (outro PC), o Windows procura o arquivo
        # no PC onde o atalho foi criado e pede usuario/senha de rede (aconteceu no PC2)
        dl = ctypes.c_void_p()
        _metodo(sl, 0, ctypes.POINTER(GUID), ctypes.POINTER(ctypes.c_void_p))(
            sl, ctypes.byref(_guid(u"{45E2B4AE-B1C3-11D0-B92F-00A0C90312E1}")), ctypes.byref(dl))
        try:
            fl = W.DWORD()
            _metodo(dl, 6, ctypes.POINTER(W.DWORD))(dl, ctypes.byref(fl))            # IShellLinkDataList::GetFlags
            _metodo(dl, 7, W.DWORD)(dl, fl.value | 0x100 | 0x40000)                # SetFlags: FORCE_NO_LINKINFO | FORCE_NO_LINKTRACK
            try: _metodo(dl, 5, W.DWORD)(dl, 0xA0000003)                           # RemoveDataBlock(TRACKER)
            except Exception: pass
        finally:
            _metodo(dl, 2)(dl)
        _metodo(sl, 0, ctypes.POINTER(GUID), ctypes.POINTER(ctypes.c_void_p))(
            sl, ctypes.byref(_guid(u"{0000010B-0000-0000-C000-000000000046}")), ctypes.byref(pf))
        _metodo(pf, 6, W.LPCWSTR, W.BOOL)(pf, lnk, True)                 # IPersistFile::Save
    finally:
        if pf: _metodo(pf, 2)(pf)
        _metodo(sl, 2)(sl)
    # o Windows grava o TrackerDataBlock (nome deste PC) mesmo com FORCE_NO_LINKTRACK quando o alvo existe: tira
    # (bloco de 0x60 bytes com assinatura 0xA0000003 no fim do arquivo); a pasta copiada para outro PC nao pede senha
    try:
        d = open(lnk, "rb").read()
        i = d.find("\x60\x00\x00\x00\x03\x00\x00\xa0")
        if i >= 0:
            f = open(lnk, "wb"); f.write(d[:i] + d[i + 0x60:]); f.close()
    except Exception as e:
        log(u"atalho: nao consegui tirar o rastreamento: %s" % e)

def atalho_do_mod():
    """refaz <mod>\\coop_launcher.lnk apontando para este PC (a Oficina pode estar em outra biblioteca da Steam)"""
    alvo = os.path.join(PYDIR, u"coop_launcher.exe")
    if not os.path.isfile(alvo): return
    try:
        criar_atalho(os.path.join(MOD, u"coop_launcher.lnk"), alvo, TOOLS, os.path.join(TOOLS, u"coop_launcher.ico"))
    except Exception as e:
        log(u"nao consegui refazer o atalho: %s" % e)

# ------------------------------------------------------------------ logica (igual ao coop_launcher.exe v112)
# v114: idiomas do mod (codigo gravado em coop_idioma.txt, nome na lista do botao). Para um idioma novo: por aqui e
# dar o texto dele em cada T() deste arquivo, no TR() do main.lua, no coop_textos.py, e no auxiliar.
IDIOMAS = (("pt", u"Portugu\u00eas (Brasil)"), ("en", u"English"), ("tr", u"T\u00fcrk\u00e7e"))

def arq_idioma():
    return os.path.join(MOD, u"lua", u"coop_idioma.txt")

def ler_idioma():
    """v89c: o idioma escolhido aqui vale SO para o mod (lua\\coop_idioma.txt)"""
    try:
        a = arq_idioma()
        if os.path.isfile(a):
            t = open(a, "rb").read().strip().lower().replace("idioma", "")
            for cod, _ in IDIOMAS:
                if cod in t: return cod
    except Exception:
        pass
    # primeira vez: o idioma do Windows (portugues -> pt, turco -> tr, o resto -> ingles)
    try:
        return {0x16: "pt", 0x1F: "tr"}.get(k32.GetUserDefaultUILanguage() & 0x3FF, "en")
    except Exception:
        return "en"

def da_oficina():
    return u"\\workshop\\content\\48700\\" in (MOD.replace(u"/", u"\\") + u"\\").lower()

def ler_reg(raiz, chave, valor):
    try:
        k = _winreg.OpenKey(raiz, chave)
        try: return _winreg.QueryValueEx(k, valor)[0]
        finally: _winreg.CloseKey(k)
    except Exception:
        return None

def achar_jogo():
    """o mod ja esta em <jogo>\\Modules\\<mod>, ou o registro da instalacao, ou as bibliotecas da Steam"""
    pai = os.path.dirname(MOD)
    if os.path.basename(pai).lower() == u"modules":
        g = os.path.dirname(pai)
        if os.path.isfile(os.path.join(g, u"mb_warband.exe")): return g
    for chave in (r"SOFTWARE\WOW6432Node\mount&blade warband", r"SOFTWARE\mount&blade warband"):
        p = ler_reg(_winreg.HKEY_LOCAL_MACHINE, chave, "install_path")
        if p and os.path.isfile(os.path.join(p, u"mb_warband.exe")): return p.rstrip(u"\\")
    steam = ler_reg(_winreg.HKEY_CURRENT_USER, r"Software\Valve\Steam", "SteamPath")
    if steam:
        libs = [steam.replace(u"/", u"\\")]
        vdf = os.path.join(steam, u"steamapps", u"libraryfolders.vdf")
        try:
            for linha in open(vdf, "rb").read().decode("utf-8", "replace").splitlines():
                m = re.search(u'"path"\\s+"([^"]+)"', linha)
                if m: libs.append(m.group(1).replace(u"\\\\", u"\\"))
        except Exception:
            pass
        for lib in libs:
            g = os.path.join(lib, u"steamapps", u"common", u"MountBlade Warband")
            if os.path.isfile(os.path.join(g, u"mb_warband.exe")): return g
    return None

def versao_lua(pasta):
    try:
        m = re.search(r"main\.lua (v\d+)", open(os.path.join(pasta, u"lua", u"main.lua"), "rb").read())
        if m: return m.group(1)
    except Exception:
        pass
    return "?"

def eh_juncao(p):
    a = k32.GetFileAttributesW(p)
    return a != 0xFFFFFFFF and (a & 0x400) != 0

def arq_config_wse2():
    b = ctypes.create_unicode_buffer(260)
    ctypes.windll.shell32.SHGetFolderPathW(None, 5, None, 0, b)          # 5 = Documentos (vale com OneDrive)
    return os.path.join(b.value, u"Mount&Blade Warband WSE2", u"rgl_config.ini")

def corrigir_tela(arq):
    """v122: TELA PRETA AO ABRIR. Com tela cheia exclusiva numa resolucao minuscula (640x480, a primeira da lista do
    launcher do WSE2) o jogo carrega, mas o jogador so ve preto. Nesse caso (e so nele) muda para tela cheia SEM BORDA,
    que usa a resolucao do monitor. Guarda uma copia ao lado. Devolve o texto do que mudou, ou None."""
    if not os.path.isfile(arq): return None
    with open(arq, "rb") as f: txt = f.read()
    def ler(k):
        m = re.search(r"(?m)^" + k + r"[ \t]*=[ \t]*([^\r\n]*)", txt)
        return m.group(1).strip().lower() if m else ""
    def num(k):
        try: return int(ler(k))
        except ValueError: return 0
    w, h = num("iFullscreenDisplayWidth"), num("iFullscreenDisplayHeight")
    if ler("bWindowed") != "false" or ler("bBorderlessFullscreen") != "false": return None
    if w <= 0 or h <= 0 or (w >= 1024 and h >= 720): return None          # 0x0 = resolucao do monitor: esta certo
    with open(arq + ".coop_bak", "wb") as f: f.write(txt)
    novo = re.sub(r"(?m)^(bBorderlessFullscreen[ \t]*=[ \t]*)[^\r\n]*", r"\g<1>true", txt)
    with open(arq, "wb") as f: f.write(novo)
    return u"tela cheia exclusiva em %dx%d trocada por tela cheia sem borda" % (w, h)

class Lancador(object):
    def __init__(self):
        self.idioma = ler_idioma()
        self.game = None
        self.luadir = None
        self.janela = None                                   # preenchido pela Janela

    def T(self, pt, en, tr=None):
        if self.idioma == "pt": return pt
        if self.idioma == "tr" and tr: return tr
        return en

    # --- avisos (MessageBox)
    def caixa(self, txt, tipo):
        h = self.janela.hwnd if self.janela else None
        return u32.MessageBoxW(h, txt, u"coop_launcher", tipo)

    def erro(self, s):
        log(u"ERRO: " + s.replace(u"\n", u" "))
        if self.janela: self.janela.estado(u"")
        self.caixa(s, 0x30)

    def pergunta(self, s, icone=0x20):
        return self.caixa(s, 0x4 | icone) == 6               # IDYES

    def gravar_idioma(self):
        cod = self.idioma
        # o mod inteiro (Lua, menus/telas/dialogos do coop, auxiliar) le coop_idioma.txt
        try:
            f = open(arq_idioma(), "wb"); f.write("idioma=" + cod + "\r\n"); f.close()
            log(u"idioma do mod: " + cod)
        except Exception as e:
            log(u"nao consegui gravar o idioma do mod: %s" % e)

    # --- jogar
    def jogar(self):
        self.gravar_idioma()                                 # instalacao nova: ainda nao ha arquivo
        if not self.preparar(): return False
        if self.janela: self.janela.estado(self.T(u"Abrindo...", u"Starting...", u"Ba\u015flat\u0131l\u0131yor..."))
        if not self.abrir_auxiliar(): return False
        if not self.abrir_wse2(): return False
        log(u"tudo aberto; o coop_launcher fecha")
        return True

    def preparar(self):
        if not os.path.isfile(os.path.join(MOD, u"module.ini")):
            self.erro(self.T(u"O coop_launcher tem que ficar dentro da pasta do mod (junto do module.ini).",
                             u"coop_launcher must be inside the mod folder (next to module.ini).",
                             u"coop_launcher mod klas\u00f6r\u00fcn\u00fcn i\u00e7inde olmal\u0131 (module.ini dosyas\u0131n\u0131n yan\u0131nda)."))
            return False
        self.game = achar_jogo()
        if self.game is None:
            self.erro(self.T(u"N\u00e3o encontrei o Mount & Blade: Warband instalado pela Steam.",
                             u"Could not find Mount & Blade: Warband installed through Steam.",
                             u"Steam \u00fczerinden y\u00fcklenmi\u015f Mount & Blade: Warband bulunamad\u0131."))
            return False
        log(u"pasta do jogo: " + self.game)
        if not os.path.isfile(os.path.join(self.game, u"wse2_launcher.exe")):
            self.erro(self.T(u"O WSE2 n\u00e3o est\u00e1 instalado na pasta do jogo:\n" + self.game +
                             u"\n\nInstale o WSE2 (Warband Script Enhancer 2) e abra o coop_launcher de novo.",
                             u"WSE2 is not installed in the game folder:\n" + self.game +
                             u"\n\nInstall WSE2 (Warband Script Enhancer 2) and open coop_launcher again.",
                             u"WSE2 oyun klas\u00f6r\u00fcnde y\u00fckl\u00fc de\u011fil:\n" + self.game +
                             u"\n\nWSE2'yi (Warband Script Enhancer 2) y\u00fckleyin ve coop_launcher'\u0131 yeniden a\u00e7\u0131n."))
            return False
        pasta = self.ligar_modulo()
        if pasta is None: return False
        self.luadir = os.path.join(pasta, u"lua")
        return self.testar_python()

    def ligar_modulo(self):
        """<jogo>\\Modules\\warband_coop tem que existir. v112: o launcher da OFICINA usa so a Oficina e nunca mexe em
        Modules (nada de aviso de instalacao manual, nada de juncao); o de Modules\\warband_coop usa so Modules."""
        if da_oficina():
            log(u"mod da Oficina: uso so esta pasta (modulo '" + MODULO_OFICINA + u"'); Modules nao e tocada")
            return MOD
        link = os.path.join(self.game, u"Modules", MODULO)
        if os.path.normcase(os.path.abspath(link)).rstrip(u"\\") == os.path.normcase(MOD):
            return link                                      # o mod ja esta em Modules\warband_coop
        if os.path.isdir(link):
            if not eh_juncao(link):
                # v89e: instalacao manual em Modules\warband_coop: o jogo usaria ELA. Pergunta se pode RENOMEAR.
                va, ve = versao_lua(link), versao_lua(MOD)
                log(u"ja existe uma pasta de verdade em %s (versao %s; esta e %s)" % (link, va, ve))
                if not self.pergunta(self.T(
                        u"Existe uma instala\u00e7\u00e3o manual do mod em:\n" + link + u"\n(vers\u00e3o " + va + u")\n\n" +
                        u"O jogo usaria ela, e n\u00e3o esta (vers\u00e3o " + ve + u").\n\nRenomear a pasta antiga (nada \u00e9 apagado) e usar esta?",
                        u"There is a manual install of the mod in:\n" + link + u"\n(version " + va + u")\n\n" +
                        u"The game would use it instead of this one (version " + ve + u").\n\nRename the old folder (nothing is deleted) and use this one?",
                        u"Modun elle yap\u0131lm\u0131\u015f bir kurulumu var:\n" + link + u"\n(s\u00fcr\u00fcm " + va + u")\n\n" +
                        u"Oyun bunun yerine onu kullan\u0131r (bu s\u00fcr\u00fcm " + ve + u").\n\nEski klas\u00f6r yeniden adland\u0131r\u0131ls\u0131n (hi\u00e7bir \u015fey silinmez) ve bu kullan\u0131ls\u0131n m\u0131?")):
                    return link
                novo = link + u"_antigo"
                i = 2
                while os.path.isdir(novo):
                    novo = link + u"_antigo" + unicode(i); i += 1
                try:
                    os.rename(link, novo)
                    log(u"pasta antiga renomeada para " + novo)
                except Exception as e:
                    log(u"nao consegui renomear a pasta antiga: %s" % e)
                    self.erro(self.T(u"N\u00e3o consegui renomear a pasta antiga (feche o jogo e tente de novo):\n",
                                     u"Could not rename the old folder (close the game and try again):\n",
                                     u"Eski klas\u00f6r yeniden adland\u0131r\u0131lamad\u0131 (oyunu kapat\u0131p tekrar deneyin):\n") + link)
                    return None
            else:
                try: os.rmdir(link)                          # juncao antiga (outra pasta): refaz
                except Exception as e: log(u"nao consegui apagar a juncao antiga: %s" % e)
        try:
            cod = criar_processo(sys_dir(u"System32", u"cmd.exe") + u" /c mklink /J " + q(link) + u" " + q(MOD),
                                 TOOLS, CREATE_NO_WINDOW, mostrar=0, esperar=10000)
            log(u"mklink: codigo %s" % cod)
        except Exception as e:
            log(u"mklink falhou: %s" % e)
        if not os.path.isfile(os.path.join(link, u"module.ini")):
            self.erro(self.T(u"N\u00e3o consegui ligar o mod \u00e0 pasta do jogo:\n" + link,
                             u"Could not link the mod to the game folder:\n" + link,
                             u"Mod oyun klas\u00f6r\u00fcne ba\u011flanamad\u0131:\n" + link))
            return None
        log(u"juncao criada: " + link + u" -> " + MOD)
        return link

    def python_roda(self, py):
        try:
            env = ambiente(tirar=("PYTHONPATH",), por={u"PYTHONHOME": PYDIR})
            cod = criar_processo(q(py) + u' -S -c "import socket, select, ctypes, zlib"', TOOLS, CREATE_NO_WINDOW,
                                 mostrar=0, env=env, esperar=15000)
            return cod == 0
        except Exception as e:
            log(u"teste do python: %s" % e)
            return False

    def testar_python(self):
        """o Python portatil precisa do runtime do Visual C++ 2008 (vai junto como assembly local; se faltar, instala)"""
        py = os.path.join(PYDIR, u"python.exe")
        if not os.path.isfile(py):
            self.erro(self.T(u"Falta o Python do mod em " + PYDIR, u"The mod's Python is missing in " + PYDIR,
                             u"Modun Python'u eksik: " + PYDIR))
            return False
        if self.python_roda(py): return True
        redist = os.path.join(TOOLS, u"redist", u"vcredist_x86.exe")
        log(u"o Python do mod nao rodou (falta o runtime do Visual C++ 2008?)")
        if os.path.isfile(redist) and self.pergunta(self.T(
                u"O auxiliar do coop precisa do Microsoft Visual C++ 2008 (x86), que n\u00e3o est\u00e1 neste PC.\nInstalar agora?",
                u"The coop helper needs Microsoft Visual C++ 2008 (x86), which is not on this PC.\nInstall it now?",
                u"Coop yard\u0131mc\u0131s\u0131 Microsoft Visual C++ 2008 (x86) gerektiriyor ve bu bilgisayarda y\u00fckl\u00fc de\u011fil.\n\u015eimdi y\u00fcklensin mi?")):
            try: executar_admin(redist, u"/q")
            except Exception as e: log(u"instalacao do runtime: %s" % e)
            if self.python_roda(py): return True
        self.erro(self.T(u"O auxiliar do coop n\u00e3o conseguiu iniciar. Instale o \"Microsoft Visual C++ 2008 Redistributable (x86)\" e tente de novo.",
                         u"The coop helper could not start. Install \"Microsoft Visual C++ 2008 Redistributable (x86)\" and try again.",
                         u"Coop yard\u0131mc\u0131s\u0131 ba\u015flat\u0131lamad\u0131. \"Microsoft Visual C++ 2008 Redistributable (x86)\" paketini y\u00fckleyip tekrar deneyin."))
        return False

    def abrir_auxiliar(self):
        # v89b: python.exe (com janela de console) aberto MINIMIZADO: o jogador ve o auxiliar na barra de tarefas
        py = os.path.join(PYDIR, u"python.exe")
        script = os.path.join(TOOLS, u"coop_helper.py")
        cmd = (q(py) + u" -S " + q(script) + u" --luadir " + q(self.luadir) + u" --gamedir " + q(self.game) +
               u" --sair-com-jogo")
        if not criar(cmd, TOOLS, 7):                         # 7 = SW_SHOWMINNOACTIVE
            self.erro(self.T(u"N\u00e3o consegui abrir o auxiliar do coop.", u"Could not start the coop helper.",
                             u"Coop yard\u0131mc\u0131s\u0131 a\u00e7\u0131lamad\u0131."))
            return False
        log(u"auxiliar aberto: " + cmd)
        return True

    def abrir_wse2(self):
        """v89f: abre o LAUNCHER DO WSE2 com o modulo deste launcher ja escolhido"""
        try:
            k = _winreg.CreateKey(_winreg.HKEY_CURRENT_USER, r"Software\MountAndBladeWarbandKeys")
            _winreg.SetValueEx(k, "last_module_warband", 0, _winreg.REG_SZ, MODULO_OFICINA if da_oficina() else MODULO)
            _winreg.CloseKey(k)
        except Exception as e:
            log(u"nao consegui escolher o mod no launcher do WSE2: %s" % e)
        try:
            mudou = corrigir_tela(arq_config_wse2())
            if mudou: log(u"config do WSE2: " + mudou)
        except Exception as e:
            log(u"nao consegui conferir a config de tela do WSE2: %s" % e)
        exe = os.path.join(self.game, u"wse2_launcher.exe")
        if not os.path.isfile(exe) or not criar(q(exe), self.game):
            self.erro(self.T(u"N\u00e3o consegui abrir o launcher do WSE2.", u"Could not start the WSE2 launcher.",
                             u"WSE2 ba\u015flat\u0131c\u0131s\u0131 a\u00e7\u0131lamad\u0131."))
            return False
        log(u"launcher do WSE2 aberto")
        return True

# ------------------------------------------------------------------ janela (API do Windows)
LRESULT = W.LPARAM
WNDPROC = ctypes.WINFUNCTYPE(LRESULT, W.HWND, W.UINT, W.WPARAM, W.LPARAM)

class WNDCLASSEXW(ctypes.Structure):
    _fields_ = [("cbSize", W.UINT), ("style", W.UINT), ("lpfnWndProc", WNDPROC), ("cbClsExtra", ctypes.c_int),
                ("cbWndExtra", ctypes.c_int), ("hInstance", W.HINSTANCE), ("hIcon", W.HICON), ("hCursor", W.HANDLE),
                ("hbrBackground", W.HBRUSH), ("lpszMenuName", W.LPCWSTR), ("lpszClassName", W.LPCWSTR),
                ("hIconSm", W.HICON)]

class PAINTSTRUCT(ctypes.Structure):
    _fields_ = [("hdc", W.HDC), ("fErase", W.BOOL), ("rcPaint", W.RECT), ("fRestore", W.BOOL),
                ("fIncUpdate", W.BOOL), ("rgbReserved", ctypes.c_byte * 32)]

class DRAWITEMSTRUCT(ctypes.Structure):
    _fields_ = [("CtlType", W.UINT), ("CtlID", W.UINT), ("itemID", W.UINT), ("itemAction", W.UINT),
                ("itemState", W.UINT), ("hwndItem", W.HWND), ("hDC", W.HDC), ("rcItem", W.RECT),
                ("itemData", ctypes.c_size_t)]

class BITMAP(ctypes.Structure):
    _fields_ = [("bmType", W.LONG), ("bmWidth", W.LONG), ("bmHeight", W.LONG), ("bmWidthBytes", W.LONG),
                ("bmPlanes", W.WORD), ("bmBitsPixel", W.WORD), ("bmBits", ctypes.c_void_p)]

class MSG(ctypes.Structure):
    _fields_ = [("hwnd", W.HWND), ("message", W.UINT), ("wParam", W.WPARAM), ("lParam", W.LPARAM),
                ("time", W.DWORD), ("pt", W.POINT)]

u32.DefWindowProcW.argtypes = [W.HWND, W.UINT, W.WPARAM, W.LPARAM]
u32.DefWindowProcW.restype = LRESULT
u32.CreateWindowExW.argtypes = [W.DWORD, W.LPCWSTR, W.LPCWSTR, W.DWORD, ctypes.c_int, ctypes.c_int, ctypes.c_int,
                                ctypes.c_int, W.HWND, ctypes.c_void_p, W.HINSTANCE, ctypes.c_void_p]
u32.CreateWindowExW.restype = W.HWND
u32.RegisterClassExW.argtypes = [ctypes.POINTER(WNDCLASSEXW)]
u32.SendMessageW.argtypes = [W.HWND, W.UINT, W.WPARAM, W.LPARAM]
u32.SendMessageW.restype = LRESULT
u32.MessageBoxW.argtypes = [W.HWND, W.LPCWSTR, W.LPCWSTR, W.UINT]
u32.LoadCursorW.argtypes = [W.HINSTANCE, ctypes.c_void_p]
u32.LoadCursorW.restype = W.HANDLE
u32.SetCursor.argtypes = [W.HANDLE]
u32.LoadImageW.argtypes = [W.HINSTANCE, W.LPCWSTR, W.UINT, ctypes.c_int, ctypes.c_int, W.UINT]
u32.LoadImageW.restype = W.HANDLE
u32.BeginPaint.argtypes = [W.HWND, ctypes.POINTER(PAINTSTRUCT)]
u32.BeginPaint.restype = W.HDC
u32.EndPaint.argtypes = [W.HWND, ctypes.POINTER(PAINTSTRUCT)]
u32.FillRect.argtypes = [W.HDC, ctypes.POINTER(W.RECT), W.HBRUSH]
u32.FrameRect.argtypes = [W.HDC, ctypes.POINTER(W.RECT), W.HBRUSH]
u32.DrawTextW.argtypes = [W.HDC, W.LPCWSTR, ctypes.c_int, ctypes.POINTER(W.RECT), W.UINT]
u32.GetWindowTextW.argtypes = [W.HWND, W.LPWSTR, ctypes.c_int]
u32.SetWindowTextW.argtypes = [W.HWND, W.LPCWSTR]
u32.EnableWindow.argtypes = [W.HWND, W.BOOL]
u32.UpdateWindow.argtypes = [W.HWND]
u32.InvalidateRect.argtypes = [W.HWND, ctypes.c_void_p, W.BOOL]
u32.DestroyWindow.argtypes = [W.HWND]
u32.ShowWindow.argtypes = [W.HWND, ctypes.c_int]
u32.GetMessageW.argtypes = [ctypes.POINTER(MSG), W.HWND, W.UINT, W.UINT]
u32.IsDialogMessageW.argtypes = [W.HWND, ctypes.POINTER(MSG)]
u32.TranslateMessage.argtypes = [ctypes.POINTER(MSG)]
u32.DispatchMessageW.argtypes = [ctypes.POINTER(MSG)]
u32.AdjustWindowRect.argtypes = [ctypes.POINTER(W.RECT), W.DWORD, W.BOOL]
u32.GetDC.argtypes = [W.HWND]
u32.GetDC.restype = W.HDC
u32.ReleaseDC.argtypes = [W.HWND, W.HDC]
g32.CreateSolidBrush.argtypes = [W.DWORD]
g32.CreateSolidBrush.restype = W.HBRUSH
g32.CreateFontW.argtypes = [ctypes.c_int] * 5 + [W.DWORD] * 8 + [W.LPCWSTR]
g32.CreateFontW.restype = W.HFONT
g32.SelectObject.argtypes = [W.HDC, W.HGDIOBJ]
g32.SelectObject.restype = W.HGDIOBJ
g32.SetBkMode.argtypes = [W.HDC, ctypes.c_int]
g32.SetBkColor.argtypes = [W.HDC, W.DWORD]
g32.SetTextColor.argtypes = [W.HDC, W.DWORD]
g32.CreateCompatibleDC.argtypes = [W.HDC]
g32.CreateCompatibleDC.restype = W.HDC
g32.DeleteDC.argtypes = [W.HDC]
g32.SetStretchBltMode.argtypes = [W.HDC, ctypes.c_int]
g32.SetBrushOrgEx.argtypes = [W.HDC, ctypes.c_int, ctypes.c_int, ctypes.c_void_p]
g32.StretchBlt.argtypes = [W.HDC] + [ctypes.c_int] * 4 + [W.HDC] + [ctypes.c_int] * 4 + [W.DWORD]
g32.GetObjectW.argtypes = [W.HANDLE, ctypes.c_int, ctypes.c_void_p]
g32.GetDeviceCaps.argtypes = [W.HDC, ctypes.c_int]

def RGB(r, g, b):
    return r | (g << 8) | (b << 16)

COR_FUNDO = RGB(236, 226, 200)
ID_IDIOMA, ID_JOGAR, ID_SAIR = 101, 103, 105
ID_MENU_IDIOMA = 200                                         # + indice em IDIOMAS (itens da lista do botao)
WM_DESTROY, WM_PAINT, WM_CLOSE, WM_SETFONT, WM_DRAWITEM = 0x2, 0xF, 0x10, 0x30, 0x2B
WM_COMMAND, WM_CTLCOLORSTATIC, WM_CTLCOLORBTN = 0x111, 0x138, 0x135
BM_GETCHECK, BM_SETCHECK = 0xF0, 0xF1
WS_CHILD, WS_VISIBLE, WS_TABSTOP, WS_GROUP = 0x40000000, 0x10000000, 0x10000, 0x20000
ESTILO_JANELA = 0x00CA0000                                   # WS_OVERLAPPED | WS_CAPTION | WS_SYSMENU | WS_MINIMIZEBOX

class Janela(object):
    def __init__(self, lanc):
        self.l = lanc
        lanc.janela = self
        try: s32.SetCurrentProcessExplicitAppUserModelID(u"WarbandCoop.coop_launcher")
        except Exception: pass
        try: u32.SetProcessDPIAware()
        except Exception: pass
        dc = u32.GetDC(None)
        self.dpi = g32.GetDeviceCaps(dc, 90) or 96           # LOGPIXELSY
        u32.ReleaseDC(None, dc)
        self.esc = self.dpi / 96.0
        self.br_fundo = g32.CreateSolidBrush(COR_FUNDO)
        self.br_borda = g32.CreateSolidBrush(RGB(120, 100, 70))
        self.f_normal = self.fonte(u"Georgia", 10)
        self.f_jogar = self.fonte(u"Georgia", 13, 700)
        self.f_estado = self.fonte(u"Segoe UI", 8.5)
        self.bmp, self.bw, self.bh = None, 0, 0
        bmp = os.path.join(MOD, u"main.bmp")
        if os.path.isfile(bmp):
            self.bmp = u32.LoadImageW(None, bmp, 0, 0, 0, 0x10)   # IMAGE_BITMAP, LR_LOADFROMFILE
            if self.bmp:
                b = BITMAP()
                g32.GetObjectW(self.bmp, ctypes.sizeof(b), ctypes.byref(b))
                self.bw, self.bh = b.bmWidth, abs(b.bmHeight)
        self.proc = WNDPROC(self.wndproc)                    # referencia guardada (senao o callback e coletado)
        hinst = k32.GetModuleHandleW(None)
        wc = WNDCLASSEXW()
        wc.cbSize = ctypes.sizeof(wc)
        wc.style = 3                                         # CS_HREDRAW | CS_VREDRAW
        wc.lpfnWndProc = self.proc
        wc.hInstance = hinst
        wc.hCursor = u32.LoadCursorW(None, 32512)            # IDC_ARROW
        wc.hbrBackground = self.br_fundo
        wc.lpszClassName = u"coop_launcher_janela"
        u32.RegisterClassExW(ctypes.byref(wc))
        r = W.RECT(0, 0, self.e(380), self.e(456))              # v136: sem o botao Criar personagem
        u32.AdjustWindowRect(ctypes.byref(r), ESTILO_JANELA, False)
        lw, lh = r.right - r.left, r.bottom - r.top
        x = (u32.GetSystemMetrics(0) - lw) // 2
        y = (u32.GetSystemMetrics(1) - lh) // 2
        self.hwnd = u32.CreateWindowExW(0, wc.lpszClassName, u"coop_launcher", ESTILO_JANELA, x, y, lw, lh,
                                        None, None, hinst, None)
        ico = os.path.join(TOOLS, u"coop_launcher.ico")
        if os.path.isfile(ico):
            for tipo, lado in ((1, 32), (0, 16)):            # WM_SETICON: ICON_BIG, ICON_SMALL
                h = u32.LoadImageW(None, ico, 1, self.e(lado), self.e(lado), 0x10)   # IMAGE_ICON, LR_LOADFROMFILE
                if h: u32.SendMessageW(self.hwnd, 0x80, tipo, h)
        # v114: rotulo a esquerda e, a direita, um botao pequeno com o idioma atual; clicar abre a lista de idiomas
        self.lb_idioma = self.filho(u"STATIC", 0x200, 0, (22, 322, 170, 30), self.f_normal)   # SS_CENTERIMAGE
        self.bt_idioma = self.filho(u"BUTTON", 0xB | WS_TABSTOP | WS_GROUP, ID_IDIOMA, (195, 323, 165, 28),
                                    self.f_normal)
        self.bt_jogar = self.filho(u"BUTTON", 0xB | WS_TABSTOP | WS_GROUP, ID_JOGAR, (20, 362, 340, 44), self.f_jogar)
        self.bt_sair = self.filho(u"BUTTON", 0xB | WS_TABSTOP, ID_SAIR, (260, 416, 100, 28), self.f_normal)
        self.lb_estado = self.filho(u"STATIC", 0, 0, (20, 414, 235, 36), self.f_estado)
        self.cores = {                                       # botao: (fundo, texto, borda?)
            ID_IDIOMA: (RGB(214, 198, 160), RGB(60, 44, 24)),
            ID_JOGAR: (RGB(70, 54, 32), RGB(240, 226, 190)),
            ID_SAIR: (COR_FUNDO, RGB(0, 0, 0)),
        }
        self.aplicar_textos()
        u32.ShowWindow(self.hwnd, 1)
        u32.UpdateWindow(self.hwnd)
        u32.SetFocus(self.bt_jogar)

    def e(self, v):
        return int(round(v * self.esc))

    def fonte(self, nome, pt, peso=400):
        return g32.CreateFontW(-int(round(pt * self.dpi / 72.0)), 0, 0, 0, peso, 0, 0, 0, 1, 0, 0, 5, 0, nome)

    def filho(self, classe, estilo, ident, ret, fonte, texto=u""):
        x, y, w, h = ret
        hw = u32.CreateWindowExW(0, classe, texto, WS_CHILD | WS_VISIBLE | estilo, self.e(x), self.e(y), self.e(w),
                                 self.e(h), self.hwnd, ctypes.c_void_p(ident), None, None)
        u32.SendMessageW(hw, WM_SETFONT, fonte, 1)
        return hw

    def aplicar_textos(self):
        T = self.l.T
        u32.SetWindowTextW(self.lb_idioma, T(u"Idioma do mod:", u"Mod language:", u"Mod dili:"))
        u32.SetWindowTextW(self.bt_idioma, dict(IDIOMAS).get(self.l.idioma, u"English"))
        u32.SetWindowTextW(self.bt_jogar, T(u"Jogar", u"Play", u"Oyna"))
        u32.SetWindowTextW(self.bt_sair, T(u"Sair", u"Exit", u"\u00c7\u0131k\u0131\u015f"))
        self.estado(u"")
        for b in (self.bt_idioma, self.bt_jogar, self.bt_sair): u32.InvalidateRect(b, None, True)

    def estado(self, s):
        u32.SetWindowTextW(self.lb_estado, s)
        u32.InvalidateRect(self.hwnd, None, True)
        u32.UpdateWindow(self.hwnd)

    def trocar_idioma(self, cod=None):
        """v114: cod = idioma escolhido na lista (None: so garante o arquivo gravado). Os textos mudam na hora."""
        if cod is None: cod = self.l.idioma
        if cod != self.l.idioma or not os.path.isfile(arq_idioma()):
            self.l.idioma = cod
            self.l.gravar_idioma()
        self.aplicar_textos()

    def lista_idiomas(self):
        """v114: lista de idiomas logo abaixo do botao; o atual vem marcado"""
        menu = u32.CreatePopupMenu()
        for i, (cod, nome) in enumerate(IDIOMAS):
            u32.AppendMenuW(menu, 0x8 if cod == self.l.idioma else 0, ID_MENU_IDIOMA + i, nome)   # MF_CHECKED
        r = W.RECT()
        u32.GetWindowRect(self.bt_idioma, ctypes.byref(r))
        esc = u32.TrackPopupMenu(menu, 0x100 | 0x80 | 0x2, r.left, r.bottom, 0, self.hwnd, None)
        u32.DestroyMenu(menu)                                # TPM_RETURNCMD | TPM_NONOTIFY | TPM_RIGHTBUTTON
        i = esc - ID_MENU_IDIOMA
        if 0 <= i < len(IDIOMAS):
            self.trocar_idioma(IDIOMAS[i][0])

    def ocupado(self, botao, fn):
        u32.EnableWindow(botao, False)
        u32.SetCursor(u32.LoadCursorW(None, 32514))          # IDC_WAIT
        fechar = False
        try:
            fechar = fn()
        except Exception as e:
            import traceback
            log(u"erro: " + _u(traceback.format_exc()))
            self.l.erro(self.l.T(u"Erro inesperado: ", u"Unexpected error: ", u"Beklenmeyen hata: ") + _u(str(e)))
        finally:
            u32.SetCursor(u32.LoadCursorW(None, 32512))
            u32.EnableWindow(botao, True)
        if fechar:
            u32.DestroyWindow(self.hwnd)

    def pintar(self):
        ps = PAINTSTRUCT()
        dc = u32.BeginPaint(self.hwnd, ctypes.byref(ps))
        if self.bmp and self.bw and self.bh:
            ax, ay, aw, ah = self.e(20), self.e(14), self.e(340), self.e(275)
            k = min(float(aw) / self.bw, float(ah) / self.bh)  # "Zoom": cabe inteira, centralizada
            w, h = int(self.bw * k), int(self.bh * k)
            mdc = g32.CreateCompatibleDC(dc)
            velho = g32.SelectObject(mdc, self.bmp)
            g32.SetStretchBltMode(dc, 4)                     # HALFTONE
            g32.SetBrushOrgEx(dc, 0, 0, None)
            g32.StretchBlt(dc, ax + (aw - w) // 2, ay + (ah - h) // 2, w, h, mdc, 0, 0, self.bw, self.bh, 0xCC0020)
            g32.SelectObject(mdc, velho)
            g32.DeleteDC(mdc)
        u32.EndPaint(self.hwnd, ctypes.byref(ps))

    def desenhar_botao(self, lparam):
        d = ctypes.cast(lparam, ctypes.POINTER(DRAWITEMSTRUCT)).contents
        fundo, texto = self.cores.get(d.CtlID, (COR_FUNDO, 0))
        if d.itemState & 1:                                  # ODS_SELECTED: escurece
            fundo = RGB(max(0, (fundo & 0xFF) - 30), max(0, ((fundo >> 8) & 0xFF) - 30), max(0, ((fundo >> 16) & 0xFF) - 30))
        if d.itemState & 4:                                  # ODS_DISABLED
            texto = RGB(150, 140, 120)
        br = g32.CreateSolidBrush(fundo)
        r = d.rcItem
        u32.FillRect(d.hDC, ctypes.byref(r), br)
        g32.DeleteObject(br)
        u32.FrameRect(d.hDC, ctypes.byref(r), self.br_borda)
        buf = ctypes.create_unicode_buffer(128)
        u32.GetWindowTextW(d.hwndItem, buf, 128)
        g32.SetBkMode(d.hDC, 1)                              # TRANSPARENT
        g32.SetTextColor(d.hDC, texto)
        if d.CtlID == ID_IDIOMA:                             # v114: nome do idioma a esquerda + setinha para baixo
            lado = self.e(5)
            cx, cy = r.right - self.e(14), (r.top + r.bottom) // 2
            pts = (W.POINT * 3)(W.POINT(cx - lado, cy - lado // 2), W.POINT(cx + lado, cy - lado // 2),
                                W.POINT(cx, cy + lado // 2 + 1))
            brs = g32.CreateSolidBrush(texto)
            velho = g32.SelectObject(d.hDC, brs)
            velhaP = g32.SelectObject(d.hDC, g32.GetStockObject(8))   # NULL_PEN
            g32.Polygon(d.hDC, pts, 3)
            g32.SelectObject(d.hDC, velhaP)
            g32.SelectObject(d.hDC, velho)
            g32.DeleteObject(brs)
            rt = W.RECT(r.left + self.e(10), r.top, r.right - self.e(26), r.bottom)
            u32.DrawTextW(d.hDC, buf.value, -1, ctypes.byref(rt), 0x24)   # DT_LEFT | DT_VCENTER | DT_SINGLELINE
            return 1
        u32.DrawTextW(d.hDC, buf.value, -1, ctypes.byref(r), 0x25)  # DT_CENTER | DT_VCENTER | DT_SINGLELINE
        return 1

    def wndproc(self, hwnd, msg, wp, lp):
        try:
            if msg == WM_COMMAND and (wp >> 16) == 0:        # BN_CLICKED
                i = wp & 0xFFFF
                if i == ID_IDIOMA:
                    self.lista_idiomas()
                elif i == ID_JOGAR:
                    self.trocar_idioma()
                    self.ocupado(self.bt_jogar, self.l.jogar)
                elif i == ID_SAIR:
                    u32.DestroyWindow(hwnd)
                return 0
            if msg == WM_DRAWITEM:
                return self.desenhar_botao(lp)
            if msg in (WM_CTLCOLORSTATIC, WM_CTLCOLORBTN):
                g32.SetBkColor(wp, COR_FUNDO)
                g32.SetBkMode(wp, 1)
                if lp == self.lb_estado:
                    g32.SetTextColor(wp, RGB(90, 70, 40))
                return self.br_fundo
            if msg == WM_PAINT:
                self.pintar()
                return 0
            if msg == WM_DESTROY:
                u32.PostQuitMessage(0)
                return 0
        except Exception:
            import traceback
            log(u"erro na janela: " + _u(traceback.format_exc()))
        return u32.DefWindowProcW(hwnd, msg, wp, lp)

    def rodar(self):
        m = MSG()
        while u32.GetMessageW(ctypes.byref(m), None, 0, 0) > 0:
            if not u32.IsDialogMessageW(self.hwnd, ctypes.byref(m)):
                u32.TranslateMessage(ctypes.byref(m))
                u32.DispatchMessageW(ctypes.byref(m))

g32.DeleteObject.argtypes = [W.HGDIOBJ]
u32.SetFocus.argtypes = [W.HWND]
u32.CreatePopupMenu.restype = W.HMENU
u32.AppendMenuW.argtypes = [W.HMENU, W.UINT, ctypes.c_size_t, W.LPCWSTR]
u32.TrackPopupMenu.argtypes = [W.HMENU, W.UINT, ctypes.c_int, ctypes.c_int, ctypes.c_int, W.HWND, ctypes.c_void_p]
u32.DestroyMenu.argtypes = [W.HMENU]
u32.GetWindowRect.argtypes = [W.HWND, ctypes.POINTER(W.RECT)]
g32.GetStockObject.argtypes = [ctypes.c_int]
g32.GetStockObject.restype = W.HGDIOBJ
g32.Polygon.argtypes = [W.HDC, ctypes.POINTER(W.POINT), ctypes.c_int]

def main():
    try:
        open(LOG, "wb").close()
    except Exception:
        pass
    log(u"coop_launcher (Python) aberto; pasta do mod: " + MOD)
    if "--atalho" in sys.argv:                               # preparar_envio: --atalho <lnk> <alvo> <pasta> <icone> <lnk_final>
        i = sys.argv.index("--atalho")
        criar_atalho(*[_u(a) for a in sys.argv[i + 1:i + 6]])
        return
    atalho_do_mod()
    l = Lancador()
    if "--teste" in sys.argv:                                # sem janela: so confere a pasta do jogo e o Python
        l.game = achar_jogo()
        print "mod:", MOD.encode("utf-8"), "| oficina:", da_oficina(), "| jogo:", l.game, "| idioma:", ler_idioma()
        print "python roda:", l.python_roda(os.path.join(PYDIR, u"python.exe"))
        print "jogo aberto:", processo_aberto(("mb_warband_wse2.exe", "mb_warband_wse2_x64.exe"))
        return
    try:
        Janela(l).rodar()
    except Exception:
        import traceback
        log(u"erro fatal: " + _u(traceback.format_exc()))
        u32.MessageBoxW(None, _u(traceback.format_exc()), u"coop_launcher", 0x10)

if __name__ == "__main__":
    main()

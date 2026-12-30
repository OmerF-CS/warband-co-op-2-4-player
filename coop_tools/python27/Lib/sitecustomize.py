# coop (v113): python27\coop_launcher.exe e uma COPIA IDENTICA do pythonw.exe (mesmo hash: o Controle Inteligente
# de Aplicativos do Windows 11 aceita, como aceita o pythonw). Aberto por esse nome (atalho da Steam, dois cliques),
# roda o coop_tools\coop_launcher.pyw e sai. Com qualquer outro nome (python.exe do auxiliar, criador) nao faz nada.
import sys, os
if os.path.basename(sys.executable).lower() == "coop_launcher.exe":
    _script = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(sys.executable))), "coop_launcher.pyw")
    sys.argv = [_script]                                     # durante o "import site" ainda nao ha sys.argv
    try:
        import runpy
        runpy.run_path(_script, run_name="__main__")
    except BaseException:
        try:
            import traceback, ctypes
            ctypes.windll.user32.MessageBoxW(None, u"coop_launcher:\n" + traceback.format_exc().decode("mbcs", "replace"),
                                             u"coop_launcher", 0x10)
        except BaseException:
            pass
    os._exit(0)

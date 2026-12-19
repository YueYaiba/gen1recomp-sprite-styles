"""Run a LuaJIT tool script without a luajit.exe: pip install lupa
   python tools/bwbg/run_lua.py tools/bwbg/probe.lua <args...>   (from the repo root)"""
import sys
from lupa import luajit21 as lj

rt = lj.LuaRuntime(unpack_returned_tuples=True)
script, args = sys.argv[1], sys.argv[2:]
g = rt.globals()
argt = rt.table(*args)
argt[0] = script
g.arg = argt
with open(script, "r", encoding="utf-8") as f:
    src = f.read()
rt.execute(src)

# Runs a batch of bench processes under the build lock. usage: run_bench.py <batch name> <jobs json file>
# job: {"lang":"gd|cs","args":{"v":..,"cls":..,"fmt":..,"n":..}}; appends one JSON line per job to results.jsonl
import ctypes, ctypes.wintypes as W, json, os, subprocess, sys, threading, time
LOCK = "P:/scons-cache/truely-build.lock"
EXE = "P:/wt/588/engine/bin/godot.windows.editor.x86_64.mono.console.exe"
PROJ = {"gd": "P:/wt/588/testproject/typed-rows-bench/gd", "cs": "P:/wt/588/testproject/typed-rows-bench/cs"}
DATA = "P:/wt/issues/588/bench/data"
OUT = "P:/wt/issues/588/bench/results.jsonl"
LIMIT = 8 * 1024**3
class PMC(ctypes.Structure):
    _fields_ = [("cb", W.DWORD), ("PageFaultCount", W.DWORD), ("PeakWorkingSetSize", ctypes.c_size_t), ("WorkingSetSize", ctypes.c_size_t),
                ("QuotaPeakPagedPoolUsage", ctypes.c_size_t), ("QuotaPagedPoolUsage", ctypes.c_size_t), ("QuotaPeakNonPagedPoolUsage", ctypes.c_size_t),
                ("QuotaNonPagedPoolUsage", ctypes.c_size_t), ("PagefileUsage", ctypes.c_size_t), ("PeakPagefileUsage", ctypes.c_size_t)]
k32 = ctypes.windll.kernel32
k32.OpenProcess.restype = W.HANDLE
import psutil
def mem(pid):
    # (sum of the peak working sets, sum of the working sets) of the process tree (the console exe starts the editor exe)
    try:
        procs = [psutil.Process(pid)] + psutil.Process(pid).children(recursive=True)
        pk = ws = 0
        for q in procs:
            m = q.memory_info()
            pk += getattr(m, "peak_wset", m.rss); ws += m.rss
        return pk, ws
    except Exception:
        return 0, 0
def run(job):
    a = dict(job["args"]); a["dir"] = DATA
    if "runs" in job: a["runs"] = job["runs"]
    cmd = [EXE, "--headless", "--path", PROJ[job["lang"]], "--"] + [f"{k}={v}" for k, v in a.items()]
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
    state = {"killed": False, "peak": 0}
    def watch():
        while p.poll() is None:
            pk, ws = mem(p.pid)
            state["peak"] = max(state["peak"], pk)
            if ws > LIMIT:
                state["killed"] = True; p.kill(); return
            time.sleep(0.05)
    t = threading.Thread(target=watch, daemon=True); t.start()
    bench, problems, peak_at_done, checks = None, [], 0, []
    deadline = time.time() + job.get("timeout", 900)
    for line in p.stdout:
        if line.startswith("BENCH "):
            bench = line.strip()
        elif line.startswith("CHECK "):
            checks.append(line.strip())
        elif line.startswith("BENCH_DONE"):
            peak_at_done = mem(p.pid)[0]
        elif any(x in line for x in ("ERROR", "WARNING", "SCRIPT ERROR", "FAIL")):
            problems.append(line.strip()[:200])
        if time.time() > deadline:
            p.kill(); problems.append("timeout"); break
    p.wait(); t.join(timeout=1)
    res = {"job": job, "bench": bench, "peak_mb": round(max(peak_at_done, state["peak"]) / 1048576, 1), "killed": state["killed"], "problems": problems[:12], "checks": checks, "exit": p.returncode}
    with open(OUT, "a") as f:
        f.write(json.dumps(res) + "\n")
    return res
def main():
    jobs = json.load(open(sys.argv[2]))
    while os.path.exists(LOCK):
        time.sleep(15)
    open(LOCK, "w").write("588 bench " + sys.argv[1])
    try:
        for j in jobs:
            r = run(j)
            print(sys.argv[1], j["lang"], j["args"], (r["bench"] or "NO BENCH LINE")[:140], r["peak_mb"], "MB", r["problems"][:1], flush=True)
    finally:
        os.remove(LOCK)
main()

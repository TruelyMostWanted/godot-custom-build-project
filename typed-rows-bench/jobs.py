import json
SIZES = [1, 10, 100, 1000, 5000, 10000, 50000, 100000]
def J(lang, v, cls="item", fmt="csv", n=10000, **kw):
    return {"lang": lang, "args": {"v": v, "cls": cls, "fmt": fmt, "n": n}, **kw}
b = {}
b["noop"] = [J("gd", "noop", n=1), J("cs", "noop", n=1)]
b["csv_gd"] = [J("gd", v, n=n) for n in SIZES for v in ["P", "D", "A", "G", "L", "B", "C", "NL", "NB", "NC"]]
b["csv_cs"] = [J("cs", v, n=n) for n in SIZES for v in ["P", "D", "A", "L", "B", "C", "F"]]
b["fmt"] = [J(l, v, fmt=f) for f in ["json", "ini", "xml", "yaml", "toml", "gdtable"] for l in ["gd", "cs"] for v in ["P", "A", "L", "B"]]
b["wide_text"] = [J(l, v, cls=c, n=n) for c in ["wide", "text"] for n in [10000, 100000] for l, vs in (("gd", ["A", "L", "B", "C", "D"]), ("cs", ["A", "L", "B", "C", "D", "F"])) for v in vs]
b["million"] = [J("gd", v, n=1000000, runs=2) for v in ["P", "C", "B", "L"]] + [J("cs", v, n=1000000, runs=2) for v in ["P", "C", "B", "L", "F"]]
b["correct"] = [{"lang": "gd", "args": {"v": "correct"}}, {"lang": "cs", "args": {"v": "correct"}}]
for k, v in b.items():
    json.dump(v, open(f"jobs_{k}.json", "w"))
    print(k, len(v))

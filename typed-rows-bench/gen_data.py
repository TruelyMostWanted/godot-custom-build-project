# Writes the CSV inputs of the #588 bench: python gen_data.py <dir>. Other formats are written by `v=gen` of the GDScript project.
import sys, os
d = sys.argv[1]
os.makedirs(d, exist_ok=True)
def item(n):
    with open(f"{d}/item_{n}.csv", "w", newline="\n") as f:
        f.write("Id,Name,Description,ItemLevel,BuyPrice,SellPrice,RequiredLevel,ItemType,Rarity,MaxStackSize\n")
        for i in range(n):
            f.write(f"{i},Item {i},A sample description for item {i} at level {i % 100},{i % 100},{(i * 37) % 5000},{(i * 13) % 2500},{i % 60},{i % 3},{i % 5},{1 + i % 99}\n")
def wide(n):
    kinds = ["float" if k % 5 == 0 else "string" if k % 5 == 3 else "int" for k in range(50)]
    with open(f"{d}/wide_{n}.csv", "w", newline="\n") as f:
        f.write(",".join(f"W{k:02d}" for k in range(50)) + "\n")
        for i in range(n):
            f.write(",".join(f"{(i * 7 + k) * 0.25}" if t == "float" else f"s{i}x{k}" if t == "string" else str((i + k * 31) % 100000) for k, t in enumerate(kinds)) + "\n")
def text(n):
    with open(f"{d}/text_{n}.csv", "w", newline="\n") as f:
        f.write("Id,T0,T1,T2,T3,T4\n")
        for i in range(n):
            f.write(f"{i}," + ",".join((f"Lorem ipsum {i} {k} dolor sit amet consectetur " * 6)[:200] for k in range(5)) + "\n")
for n in (1, 10, 100, 1000, 5000, 10000, 50000, 100000, 1000000):
    item(n)
for n in (10000, 100000):
    wide(n)
    text(n)

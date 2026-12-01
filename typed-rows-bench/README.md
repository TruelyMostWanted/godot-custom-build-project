# typed-rows-bench (#588)

Measures loading table rows into user classes (`Item`, `ItemWide`, `ItemText`) in GDScript (`gd/`) and C# (`cs/`).
Needs an editor build with the bench hook (`DataRowsBench`, `BenchRow`, branch `588-performance-typed-rows-bench`).

1. `python gen_classes.py` writes the user classes, `python gen_data.py <dir>` the CSV inputs, `v=gen` of the GDScript project the other formats.
2. `python jobs.py` writes the job lists, `python run_bench.py <batch> jobs_<batch>.json` runs them (one Godot process per job, build lock, peak memory).
3. Paths in `run_bench.py` and `cs/nuget.config` point to the worktrees used for the measurement; adjust them.

Results: issue #588 (`measured.md`).

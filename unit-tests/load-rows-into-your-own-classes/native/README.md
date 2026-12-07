# Native class for the unit tests of load-rows-into-your-own-classes

Rows loaded into a native C++ class: `ShopItemNative` (the #471 Item fields, two enums, a limiting setter) registered by a small GDExtension. `TestNative.gd` loads every format into it with `DataTable.load_array()` and `DataTableReader.read_each_into()`.

## Build (Windows, editor of our engine)

1. Build the engine (`truely/build.ps1`), you need `bin/godot.windows.editor.x86_64.mono.console.exe`.
2. Run `./build.ps1 -Godot <engine>/bin/godot.windows.editor.x86_64.mono.console.exe` in this folder (`unit-tests/load-rows-into-your-own-classes/native/`). It
   - clones [godot-cpp](https://github.com/godotengine/godot-cpp) (`master`, there is no 4.8 branch yet) into `godot-cpp/`,
   - dumps `api/extension_api.json` and `api/gdextension_interface.json` from OUR engine (`--dump-extension-api --dump-gdextension-interface-json`), so the bindings match the engine,
   - builds with SCons (`platform=windows target=template_debug gdextension_dir=api`) into `bin/`,
   - writes `user_class_rows.gdextension` (not committed: without the DLL the editor prints an error for it).
3. Run the checks: `tools/run-checks.ps1 -Godot <engine exe> -Feature load-rows-into-your-own-classes` (`TestNative.gd` runs at the end of `Test.gd`).

Needs Python, SCons and MSVC (same as the engine build). Only GDScript scenes: the class is native, so there is no C# part. Other platforms: change `platform`/`arch` in `build.ps1` and add the library line to the `.gdextension`.

`godot-cpp/`, `api/`, `bin/` and `*.gdextension` are ignored by git.

## Why the array is typed at runtime

`Array([], TYPE_OBJECT, &"ShopItemNative", null)` is the same as `Array[ShopItemNative]`, but no other check parses a missing class when the extension is not built. In your own project write `var items: Array[ShopItemNative] = []`.

Not covered: hot reload of the native class (a C++ class is fixed until the library is rebuilt and the editor restarted). Hot reload of a GDScript class is in `user-class-rows`.

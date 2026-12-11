"""Build local Potassium UI or hub bundles, including the reference resources."""

import argparse
import base64
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets" / "reference"


def literal(text):
    marks = "="
    while f"]{marks}]" in text:
        marks += "="
    return f"[{marks}[{text}]{marks}]"


DECODER = """local function decodeBase64(encoded)
    local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local lookup = {}
    for index = 1, #alphabet do lookup[alphabet:sub(index, index)] = index - 1 end
    local chunks = {}
    local accumulator, bits = 0, 0
    for index = 1, #encoded do
        local digit = lookup[encoded:sub(index, index)]
        if digit then
            accumulator = accumulator * 64 + digit
            bits += 6
            if bits >= 8 then
                bits -= 8
                chunks[#chunks + 1] = string.char(math.floor(accumulator / (2 ^ bits)) % 256)
                accumulator %= 2 ^ bits
            end
        end
    end
    return table.concat(chunks)
end
"""


def build(target):
    source = (ROOT / "src" / "ui" / "liquid_glass.luau").read_text(encoding="utf-8")
    lines = [
        "-- Generated local bundle. Rebuild with python tools/bundle_ui.py.",
        "local env = (type(getgenv) == 'function' and getgenv()) or _G",
        "local savedAssets, savedUI, savedSources = env.PotassiumAssets, env.PotassiumUI, env.PotassiumSources",
        DECODER,
        "env.PotassiumAssets = {",
    ]
    for name in ("inter-regular.ttf", "inter-medium.ttf", "inter-semibold.ttf", "lucide.ttf", "marble.png", "marble-loop.png"):
        payload = base64.b64encode((ASSETS / name).read_bytes()).decode("ascii")
        lines.append(f'    ["{name}"] = decodeBase64("{payload}"),')
    lines += [
        "}",
        f"local uiSource = {literal(source)}",
        "local uiChunk, uiError = loadstring(uiSource, 'PotassiumUI.local')",
        "assert(uiChunk, uiError)",
        "local localUI = uiChunk()",
        "env.PotassiumUI = localUI",
    ]
    if target == "hub":
        lines.append("env.PotassiumSources = {")
        for script in sorted((ROOT / "games").glob("*.luau")):
            lines.append(f'    ["games/{script.name}"] = {literal(script.read_text(encoding="utf-8"))},')
        lines.append("}")
        entry = ROOT / "loader.luau"
    else:
        entry = ROOT / "examples" / "demo.luau"
    lines += [
        f"local entry = {literal(entry.read_text(encoding='utf-8'))}",
        "local run, entryError = loadstring(entry, 'Potassium.local')",
        "assert(run, entryError)",
        "local ok, result = pcall(run)",
        "if not ok then",
        "    if env._PotassiumUIInstance then pcall(function() env._PotassiumUIInstance:Unload() end) end",
        "    env.PotassiumAssets, env.PotassiumUI, env.PotassiumSources = savedAssets, savedUI, savedSources",
        "    error(result)",
        "end",
        "return result",
        "",
    ]
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--target", choices=("demo", "hub"), default="demo")
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    output = args.output or ROOT / "dist" / ("potassium-ui-demo.luau" if args.target == "demo" else "potassium-hub.luau")
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(build(args.target), encoding="utf-8", newline="\n")
    print(f"Built {output} ({output.stat().st_size:,} bytes)")


if __name__ == "__main__":
    main()

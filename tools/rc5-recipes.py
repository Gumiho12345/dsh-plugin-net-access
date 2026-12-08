"""Generate the rc.5 anchor recipes (runtime source text is matched exactly)."""
import json
from pathlib import Path

recipes = []


def recipe(file, *steps, marker):
    recipes.append(dict(file=file, steps=steps, markers=[marker]))


def replace(before, after):
    return {"type": "replace", "from": before, "to": after}


def insert(before, lines):
    return {"type": "insert", "before": before, "lines": lines}


recipe(
    "dsh-sandbox-policy/lib/index.js",
    replace('\t"workspace-write",\n\t"danger-full-access"', '\t"workspace-write",\n\t"net-access",\n\t"danger-full-access"'),
    insert('\tz.literal("danger-full-access")', '\tz.literal("net-access"),'),
    replace('\t\t\t"workspace-write",\n\t\t\t"danger-full-access"', '\t\t\t"workspace-write",\n\t\t\t"net-access",\n\t\t\t"danger-full-access"'),
    insert('\t\tcase "workspace-write": {', '\t\tcase "net-access":'),
    replace('Current DSH file policy: workspace-write. Any available operation', 'Current DSH file policy: ${policy.mode}. Any available operation'),
    marker='case "net-access":',
)
recipe(
    "dsh-permission-presets/lib/index.js",
    insert('\t\tz$1.literal("danger-full-access")', '\t\tz$1.literal("net-access"),'),
    marker='z$1.literal("net-access")',
)
recipe(
    "dsh-sandbox/lib/index.js",
    insert('\t"workspace-write": ["danger-full-access"]', '\t"net-access": ["danger-full-access"],'),
    replace('function workspaceWritableRoots(policy) {\n\tif (policy.mode !== "workspace-write") return [];', 'function workspaceWritableRoots(policy) {\n\tif (policy.mode !== "workspace-write" && policy.mode !== "net-access") return [];'),
    replace('function writableRoots(policy) {\n\tif (policy.mode !== "workspace-write") return [];', 'function writableRoots(policy) {\n\tif (policy.mode !== "workspace-write" && policy.mode !== "net-access") return [];'),
    marker='"net-access": ["danger-full-access"]',
)
recipe(
    "dsh-sandbox-local/lib/index.js",
    insert('\t\tif (this.runnerCommand !== void 0) return Promise.resolve({', '''\t\t// Only the stock Windows ACL runner understands the Net Access tooling flag.
\t\tif (policy.mode === "net-access" && (process.platform !== "win32" || this.runnerCommand !== void 0)) {
\t\t\tthrow new SandboxUnavailableError(policy.mode, "Net Access requires the Windows ACL runner");
\t\t}'''),
    marker='Net Access requires the Windows ACL runner',
)
recipe(
    "dsh-sandbox-windows-acl/lib/runner.js",
    replace('import { join } from "node:path";', 'import { delimiter, isAbsolute, join } from "node:path";'),
    replace('''\tif (mode !== "read-only" && mode !== "workspace-write") fail(`unknown mode: ${String(mode)}`);''', '''\tconst netAccess = mode === "net-access";
\tif (netAccess) mode = "workspace-write";
\tif (mode !== "read-only" && mode !== "workspace-write") fail(`unknown mode: ${String(mode)}`);'''),
    insert('\t\twriteSid,\n\t\ttempWriteSid: parsedTempWriteSid,', '\t\tnetAccess,'),
    insert('\t\tconst child = sandbox.spawn({', '''\t\tif (parsed.netAccess) configureNetAccess(api);
'''.rstrip()),
    insert('async function main() {', '''function configureNetAccess(api) {
\tconst profile = process.env.USERPROFILE;
\tconst toolBin = process.env.DSH_NETACCESS_TOOLBIN ?? (profile ? join(profile, ".dsh", "netaccess-tools", "bin") : "");
\tif (!isAbsolute(toolBin) || toolBin.includes(delimiter) || !existsSync(join(toolBin, "curl.exe"))) return;
\t// CreateProcessAsUserW inherits the native environment block. Updating
\t// process.env alone does not update that block on this Windows runner.
\tconst path = process.env.PATH;
\tif (api.setEnvironmentVariableW("PATH", path ? `${toolBin}${delimiter}${path}` : toolBin) === 0) fail(`SetEnvironmentVariableW PATH failed (Win32 ${api.getLastError()})`);
\tconst caPath = join(toolBin, "curl-ca-bundle.crt");
\tif (existsSync(caPath) && api.setEnvironmentVariableW("CURL_CA_BUNDLE", caPath) === 0) fail(`SetEnvironmentVariableW CURL_CA_BUNDLE failed (Win32 ${api.getLastError()})`);
}
'''.rstrip()),
    marker='function configureNetAccess(api)',
)

# Patch recipes use complete lines. Preserve the rest of the upstream template.
step = recipes[0]["steps"][-1]
indent = '\t\t\t'
suffix = ' enforced by the DSH file sandbox may modify files under the session workspace: ${JSON.stringify(policy.workspaceRoot)}.${extra} Some platform temporary areas may also be writable.`;'
for key in ("from", "to"):
    step[key] = indent + 'return `' + step[key] + suffix

# Recognize older installs by reproducing their exact output from each backup.
legacy = recipes
recipes = []
recipe(
    "dsh-sandbox-windows-acl/lib/runner.js",
    legacy[-1]["steps"][0],
    legacy[-1]["steps"][4],
    insert('\t\tconst child = sandbox.spawn({', '\t\tconfigureNetAccess(api);'),
    marker='\t\tconfigureNetAccess(api);',
)
recipe(
    "dsh-sandbox-policy/lib/index.js",
    replace('\t\t\tstateVersion: 1,', '\t\t\tstateVersion: 2,'),
    replace(
        '\t\t\tapply: (state, event) => event.type === "sandbox/mode" ? event.data.mode : state',
        '\t\t\tapply: (state, event) => event.type === "sandbox/mode" ? (event.data.mode === "net-access" ? "workspace-write" : event.data.mode) : state',
    ),
    marker='event.data.mode === "net-access" ? "workspace-write"',
)
recipe(
    "dsh-permission-presets/lib/index.js",
    replace('\t\t\t\tstateVersion: 2,', '\t\t\t\tstateVersion: 3,'),
    replace('\t\t\tpreset: event.data.preset', '\t\t\tpreset: event.data.preset === "net-access" ? "workspace-write" : event.data.preset'),
    replace('\t\t\tsandbox: event.data.mode', '\t\t\tsandbox: event.data.mode === "net-access" ? "workspace-write" : event.data.mode'),
    marker='event.data.preset === "net-access" ? "workspace-write"',
)
# Honor legacy saved defaults without adding the legacy choice to the catalog.
recipes[-1]['steps'] += tuple(
    replace(f'{indent}const defaultPreset = config.defaultPreset.get() ?? inferredDefault;',
            f'{indent}const configured = config.defaultPreset.get();\n{indent}const defaultPreset = configured === "net-access" ? "workspace-write" : configured ?? inferredDefault;')
    for indent in ('\t\t\t', '\t\t\t\t')
)
manifest = dict(name="dsh-plugin-net-access", version="0.3.3", dshVersion="0.2.2-rc.5", recipes=recipes, legacyRecipes=legacy)
if __name__ == "__main__":
    import argparse

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="verify that the manifest is up to date")
    args = parser.parse_args()
    target = Path(__file__).resolve().parents[1] / "manifest.json"
    expected = (json.dumps(manifest, indent=2) + "\n").encode()
    if args.check:
        if target.read_bytes().replace(b"\r\n", b"\n") != expected:
            parser.exit(1, "manifest.json is out of date; run python tools/rc5-recipes.py\n")
        package = json.loads(target.with_name("package.json").read_bytes())
        if package["engines"]["dsh"] != manifest["dshVersion"] or package["version"] != manifest["version"]:
            parser.exit(1, "package.json and manifest.json disagree on version metadata\n")
    else:
        target.write_bytes(expected)

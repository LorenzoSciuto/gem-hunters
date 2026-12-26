// Linux source build. Keep the add-on, its licence and generated files out of normal imports.
import { execFileSync, spawnSync } from "node:child_process";
import { cpSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { isIPv4 } from "node:net";

const revision = "1d0e03811817a6ec79165e71244fd3b6be8e481c";
const [source, address, ...args] = process.argv.slice(2);
if (!isIPv4(address) || !(address === "127.0.0.1" || /^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)/.test(address)))
    throw Error("Pass the SDK directory and this computer's private IPv4 address.");
const sdk = resolve(source);
const git = (...options) => execFileSync("git", ["-C", sdk, ...options], { encoding: "utf8" }).trim();
if (git("rev-parse", "HEAD") !== revision || git("status", "--porcelain"))
    throw Error("Use a clean Controller+ SDK v0.40.6 checkout.");
const root = resolve(import.meta.dirname, "../..");
const stage = mkdtempSync(join(tmpdir(), "gem-hunters-"));
const godot = process.env.GODOT_BIN || "godot";
const env = { ...process.env, GODOT: godot, PHONE_SDK: sdk, PHONE_IP: address,
    PHONE_NODE: process.execPath, PHONE_HOST: join(import.meta.dirname, "host.mjs") };

try {
    for (const path of ["assets", "autoloads", "resources", "scenes", "shaders", "tests",
        "icon.svg", "icon.svg.import", "project.godot", "LICENSE"])
        cpSync(join(root, path), join(stage, path), { recursive: true });

    const addon = join(stage, "addons/controller_plus");
    cpSync(join(sdk, "integrations/godot/addons/controller_plus"), addon, { recursive: true });
    cpSync(join(sdk, "LICENSE.md"), join(addon, "LICENSE.md"));
    cpSync(join(import.meta.dirname, "PhoneLink.gd.in"), join(addon, "PhoneLink.gd"));

    function run(command, options) {
        const result = spawnSync(command, options, { cwd: stage, env, stdio: "inherit" });
        if (result.error) throw result.error;
        return result.status ?? 1;
    }
    if (args[0] === "--check") process.exitCode = run("./tests/run.sh", []);
    else {
        // Like start.sh, warm the asset cache before Godot can load the theme.
        const cache = spawnSync(godot, ["--headless", "--import"], { cwd: stage, env, stdio: "ignore" });
        if (cache.error) throw cache.error;
        process.exitCode = cache.status ?? 1;
        if (!process.exitCode) process.exitCode = run(godot, args);
    }
} finally {
    rmSync(stage, { recursive: true, force: true });
}

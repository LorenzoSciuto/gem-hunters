// One private, single-player ControllerHost per chosen seat. Only the child pipe
// carries host authority. Closing that pipe (even on game exit) ends the room.
import { createServer } from "node:http";
import { pathToFileURL } from "node:url";
import { join } from "node:path";
import { readFile } from "node:fs/promises";
import { isIPv4 } from "node:net";

const { PHONE_SDK, PHONE_IP } = process.env;
if (!isIPv4(PHONE_IP) || !/^[0-9a-f]{6}$/.test(process.argv[2])) throw Error("Use launch.mjs.");
const { ControllerHost, serveControllerAssets } = await import(
    pathToFileURL(join(PHONE_SDK, "adapters/node-host.mjs")));
const notices = await Promise.all(["LICENSE.md", "vendor/jsqr.LICENSE", "vendor/sha256-LICENSE.txt"]
    .map(file => readFile(join(PHONE_SDK, file), "utf8")));
const server = createServer(async (req, res) => {
    res.setHeader("Content-Security-Policy", "default-src 'self'; connect-src 'self' " +
        origin.replace("http:", "ws:") + "; img-src 'self' data: blob:; object-src 'none'; base-uri 'none'");
    res.setHeader("Link", "</licenses>; rel=license");
    if (req.url === "/licenses") {
        res.writeHead(200, { "Content-Type": "text/plain; charset=utf-8" });
        return res.end(notices.join("\n\n"));
    }
    // Do not create an install ID or send usage events, even locally.
    if (req.url === "/sdk/web/telemetry.mjs") {
        res.writeHead(200, { "Content-Type": "text/javascript" });
        return res.end("export function track() {}");
    }
    // Match the hunter's colour without changing the player's chosen pad skin.
    if (req.url === "/sdk/web/gamepad.css") {
        const css = await readFile(join(PHONE_SDK, "web/gamepad.css"), "utf8");
        res.writeHead(200, { "Content-Type": "text/css" });
        return res.end(css + `
.pad::after {content:"";position:absolute;inset:0;pointer-events:none;
            border-block:4px solid #${process.argv[2]};z-index:1}`);
    }
    if (!await serveControllerAssets(req, res)) res.writeHead(404).end();
});
await new Promise((resolve, reject) => server.once("error", reject).listen(0, PHONE_IP, resolve));
const origin = `http://${PHONE_IP}:${server.address().port}`;
const host = new ControllerHost({ server, origin, maxPlayers: 1,
    game: { id: "custom-game", name: process.argv[3], controls: {} } });
host.on("event", ({ playerId, event }) => {
    if (event === "controller-leave") host.remove(playerId);
});
const { room, hostToken, endpoint } = host.credentials();
console.log(JSON.stringify({ room, hostToken, endpoint, png: (await host.qrPNG()).toString("base64") }));
// On Linux another child can inherit an open pipe descriptor. An explicit
// stop therefore matters even when the game closes its end of the pipe.
process.stdin.once("data", () => process.stdin.destroy());
process.stdin.once("close", async () => {
    server.close();
    server.closeAllConnections();
    await host.close();
}).resume();

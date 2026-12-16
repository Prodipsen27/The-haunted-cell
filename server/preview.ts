import { spawn } from "node:child_process";
import { once } from "node:events";
import { createInterface } from "node:readline";

const server = spawn(process.execPath, ["server/main.ts"], {
  env: { ...process.env, HOST: "127.0.0.1", PORT: "0", RESULTS_DB: ":memory:" },
  stdio: ["ignore", "pipe", "inherit"],
});
let godot: ReturnType<typeof spawn> | undefined;
function stop() {
  godot?.kill();
  server.kill();
}
process.once("SIGINT", stop);
process.once("SIGTERM", stop);

try {
  const lines = createInterface({ input: server.stdout! });
  const [port] = await Promise.race([
    once(lines, "line"),
    once(server, "exit").then(() => { throw new Error("Preview server exited"); }),
  ]);
  godot = spawn(process.env.GODOT ?? "godot", ["--path", "client"], {
    stdio: "inherit",
    env: { ...process.env, NIGHT_SHIFT_PREVIEW_URL: "ws://127.0.0.1:" + port },
  });
  const [code] = await once(godot, "exit");
  if (typeof code === "number") process.exitCode = code;
} finally {
  stop();
}

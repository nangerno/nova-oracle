const fs = require("fs");
const path = require("path");

const root = __dirname;
const env = {};
for (const line of fs.readFileSync(path.join(root, ".env"), "utf8").split("\n")) {
  const trimmed = line.trim();
  if (!trimmed || trimmed.startsWith("#")) continue;
  const i = trimmed.indexOf("=");
  if (i <= 0) continue;
  env[trimmed.slice(0, i)] = trimmed.slice(i + 1);
}

module.exports = {
  apps: [
    {
      name: "nova-oracle",
      cwd: root,
      script: path.join(root, ".venv/bin/python"),
      args: "-m oracle",
      interpreter: "none",
      autorestart: true,
      max_restarts: 20,
      min_uptime: "60s",
      kill_timeout: 30000,
      treekill: true,
      env,
      error_file: path.join(root, "logs/pm2-error.log"),
      out_file: path.join(root, "logs/pm2-out.log"),
      merge_logs: true,
      time: true,
    },
    {
      name: "nova-oracle-tunnel",
      cwd: root,
      script: "/usr/local/bin/cloudflared",
      args: "tunnel --no-autoupdate --url http://127.0.0.1:8000",
      interpreter: "none",
      autorestart: true,
      max_restarts: 50,
      min_uptime: "5s",
      error_file: path.join(root, "logs/tunnel-error.log"),
      out_file: path.join(root, "logs/tunnel-out.log"),
      merge_logs: true,
      time: true,
    },
  ],
};

# Running easyCMDB on your own machine

This guide walks you through running the whole of easyCMDB on a Mac for proof-of-concept testing: the database, the API, the web app, and the MCP server that lets AI assistants such as Claude use the inventory. Nothing here touches AWS. Everything runs on your laptop, uses demo data and demo passwords, and can be thrown away and rebuilt in a few minutes.

Plan on about 30 minutes the first time, most of it waiting for installs. After that, starting everything again takes a minute or two.

## What you'll end up with

| Piece      | What it is                                                                 | Where it runs                       |
| ---------- | -------------------------------------------------------------------------- | ----------------------------------- |
| Database   | Postgres 17 in a container                                                 | `127.0.0.1:5432`                    |
| API        | The same code that runs in AWS Lambda, served by a small local web server  | `http://127.0.0.1:3000`             |
| Web app    | The easyCMDB website, with live reload                                     | `http://localhost:5173`             |
| MCP server | A small program that Claude Code or Claude Desktop starts when it needs it | no port; the AI app runs it for you |

The web app and the MCP server both talk to the API, and only the API talks to the database:

```
browser ──▶ web app (5173) ──▶ API (3000) ──▶ Postgres (5432)
Claude  ──▶ MCP server ───────▶ API (3000)
```

## Before you start

You need a Mac with [Homebrew](https://brew.sh) and Git. The three repositories, `easycmdb-api`, `easycmdb-web`, and `easycmdb-mcp`, are public on GitHub. To try the MCP server you also need [Claude Code](https://claude.com/claude-code) or Claude Desktop.

### Install the tools

Open Terminal and install everything in one go:

```bash
brew install node@24 colima docker docker-compose libpq
```

Here's what each one is for:

- **node@24** runs the API, the web app, and the MCP server. All three expect Node 24.
- **colima** runs a small Linux virtual machine that hosts containers. It replaces Docker Desktop and needs no license.
- **docker** and **docker-compose** are the command-line tools that start the database container inside Colima.
- **libpq** provides `psql`, which you'll use once to load the database tables and demo data.

Homebrew installs Node 24 and `psql` without putting them on your path, so they don't clash with other versions. Add both to your shell so every new Terminal window finds them:

```bash
echo 'export PATH="/opt/homebrew/opt/node@24/bin:/opt/homebrew/opt/libpq/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc
```

Check that it worked. You should see a version starting with `v24` and a `psql` version:

```bash
node --version
psql --version
```

### Get the code

Put the three repositories side by side in one folder. The rest of this guide assumes `~/Projects/cmdb-workspace`; use any folder you like, as long as you adjust the paths.

```bash
mkdir -p ~/Projects/cmdb-workspace
cd ~/Projects/cmdb-workspace
git clone https://github.com/karlamber/easycmdb-api.git
git clone https://github.com/karlamber/easycmdb-web.git
git clone https://github.com/karlamber/easycmdb-mcp.git
```

## Step 1: Start the database

Start Colima. The first start downloads a virtual machine image and takes a few minutes; later starts take seconds.

```bash
colima start
```

Then start Postgres from the API repository, which holds the container definition:

```bash
cd ~/Projects/cmdb-workspace/easycmdb-api
docker-compose up -d --wait
```

`--wait` returns once the database reports it's healthy. You should see `Container easycmdb-api-postgres-1 Healthy`.

> If you've told Docker where to find its plugins, `docker compose` (with a space) works too. The two are interchangeable here.

Now create the tables, then load the demo data. `psql` asks for a password each time; it's `easycmdb`.

```bash
psql -h 127.0.0.1 -U easycmdb -d easycmdb -f db/bootstrap.sql
psql -h 127.0.0.1 -U easycmdb -d easycmdb -f db/seed.sql
```

You may see a few `NOTICE: trigger ... does not exist, skipping` lines from the first command. They're expected and harmless.

`seed.sql` loads a small lab inventory: a few applications and two landscapes. For a richer demo, also load **Brightline Retail**, a made-up retailer with about 30 applications spread across AWS, Azure, on-premises data centers, and SaaS tools:

```bash
psql -h 127.0.0.1 -U easycmdb -d easycmdb -f db/brightline-retail.sql
```

Both files are safe to run more than once; they skip anything that's already there.

## Step 2: Start the API

Still in `easycmdb-api`, install the dependencies and create your local settings file:

```bash
npm ci
cp .env.example .env.local
```

The example settings already match the database container and set up two demo users, so you don't need to change anything. Start the API:

```bash
npm run dev
```

Leave this Terminal window open; the API runs until you press Ctrl+C. Check it from a second window. `curl` asks for the password; type `viewer`:

```bash
curl -u viewer http://127.0.0.1:3000/api/me
```

You should get back `{"user":"viewer","role":"viewer"}`.

> The local API doesn't reload itself when you edit its code. If you change anything under `easycmdb-api/src`, stop it with Ctrl+C and run `npm run dev` again.

## Step 3: Start the web app

Open a new Terminal window or tab:

```bash
cd ~/Projects/cmdb-workspace/easycmdb-web
npm ci
cp .env.example .env.local
```

Open `.env.local` in any text editor and change one line, so the sign-in page offers a username and password instead of single sign-on:

```
VITE_AUTH_MODE=basic
```

Then start it:

```bash
npm run dev
```

Open **http://localhost:5173** in your browser and sign in. There are two demo users:

| User     | Password | What they can do                                     |
| -------- | -------- | ---------------------------------------------------- |
| `viewer` | `viewer` | Browse everything under Discover, but change nothing |
| `admin`  | `admin`  | Everything, including the Management pages           |

The web app reloads by itself when you edit its code.

## Step 4: Set up the MCP server

The MCP server is what lets an AI assistant answer questions like "which applications handle payment card data?" or "what does checkout run on in production?" by asking the API, with the same permissions as a normal user.

Unlike the API and the web app, you don't leave it running. You build it once, then tell your AI app how to start it, and the app starts it whenever it needs it.

Build it:

```bash
cd ~/Projects/cmdb-workspace/easycmdb-mcp
npm ci
npm run build
```

The MCP server signs in to the API as one of the demo users, and that user's role is the real limit on what the AI can do. A good setup is to register it twice: once as `viewer`, for questions, and once as `admin`, for when you want the AI to make changes.

### In Claude Code

Run these from the folder where you'll use Claude Code. The full path to Node matters, because Claude Code doesn't read your shell settings:

```bash
cd ~/Projects/cmdb-workspace

claude mcp add easycmdb \
  -e EASYCMDB_API_URL=http://127.0.0.1:3000/api \
  -e EASYCMDB_USERNAME=viewer \
  -e EASYCMDB_PASSWORD=viewer \
  -- /opt/homebrew/opt/node@24/bin/node "$PWD/easycmdb-mcp/dist/index.js"

claude mcp add easycmdb-admin \
  -e EASYCMDB_API_URL=http://127.0.0.1:3000/api \
  -e EASYCMDB_USERNAME=admin \
  -e EASYCMDB_PASSWORD=admin \
  -- /opt/homebrew/opt/node@24/bin/node "$PWD/easycmdb-mcp/dist/index.js"
```

Check that both connect. You should see `✔ Connected` next to each:

```bash
claude mcp list
```

Start a new Claude Code session in that folder (sessions that were already open won't see the new servers) and try:

- "List the easyCMDB landscapes and their environments."
- "Which applications are tagged PCI_DSS, and who supports them?"
- "Give me an overview of the checkout application."
- "Using easycmdb-admin, set the runbook URL for loyalty to https://wiki.brightline.example/runbooks/loyalty-v2."

Claude asks before each tool call unless you've told it not to, so you'll see exactly what it's about to do.

### In Claude Desktop

Open **Settings → Developer → Edit Config** and add this to `claude_desktop_config.json`. Replace `YOUR-USERNAME` with your Mac username:

```json
{
	"mcpServers": {
		"easycmdb": {
			"command": "/opt/homebrew/opt/node@24/bin/node",
			"args": [
				"/Users/YOUR-USERNAME/Projects/cmdb-workspace/easycmdb-mcp/dist/index.js"
			],
			"env": {
				"EASYCMDB_API_URL": "http://127.0.0.1:3000/api",
				"EASYCMDB_USERNAME": "viewer",
				"EASYCMDB_PASSWORD": "viewer"
			}
		}
	}
}
```

Quit and reopen Claude Desktop to load it.

### Poking at it by hand

To see the raw tools and call them yourself without an AI in the middle, use the MCP Inspector. It opens in your browser:

```bash
cd ~/Projects/cmdb-workspace/easycmdb-mcp
EASYCMDB_API_URL=http://127.0.0.1:3000/api EASYCMDB_USERNAME=viewer EASYCMDB_PASSWORD=viewer npm run inspect
```

## Things worth testing

A few scenarios that exercise the whole stack:

1. **Read-only really is read-only.** Sign in to the web app as `viewer` and confirm there's no Management menu. In Claude, ask the `easycmdb` (viewer) server to create an application; it should refuse with a permissions message.
2. **Changes show up everywhere.** Change an application's support contact in the web app as `admin`, then ask Claude about that application. The answer should reflect the change straight away.
3. **Deletes are reversible.** As `admin`, deactivate an application under Management → Applications and check it disappears from the lists. Then tick **Show inactive** to find it again and reactivate it, or ask Claude (`easycmdb-admin`) to restore it.
4. **Names, not numbers.** Ask Claude about resources using names ("the prod environment in blr-aws-commerce"). It should work out the ids itself.

## Stopping and starting again

To stop for the day:

1. Press Ctrl+C in the API and web app Terminal windows.
2. Stop the virtual machine, which also stops the database:

    ```bash
    colima stop
    ```

Your data is kept. To pick up where you left off:

```bash
colima start
cd ~/Projects/cmdb-workspace/easycmdb-api && docker-compose start
npm run dev                                   # in easycmdb-api
npm run dev                                   # in a second window, in easycmdb-web
```

The MCP server needs nothing; your AI app starts it as usual. If you've pulled new MCP server code, run `npm run build` in `easycmdb-mcp` again.

> **Careful:** use `docker-compose stop` and `start`, not `down`. The database keeps its data inside the container, so `docker-compose down` throws the data away along with the container.

## Starting over with fresh data

If your test data gets into a mess, rebuild the database from scratch:

```bash
cd ~/Projects/cmdb-workspace/easycmdb-api
docker-compose down -v
docker-compose up -d --wait
psql -h 127.0.0.1 -U easycmdb -d easycmdb -f db/bootstrap.sql
psql -h 127.0.0.1 -U easycmdb -d easycmdb -f db/seed.sql
psql -h 127.0.0.1 -U easycmdb -d easycmdb -f db/brightline-retail.sql   # optional
```

Restart the API afterwards so it reconnects to the new database.

## If something goes wrong

**`docker: Cannot connect to the Docker daemon`**
Colima isn't running. Run `colima start`.

**`port 5432 is already allocated` or `address already in use`**
Another Postgres is already running on your Mac, often one installed with Homebrew. Stop it with `brew services stop postgresql@17` (or whichever version you have), or change the host port in `easycmdb-api/docker-compose.yml` and `PGPORT` in `easycmdb-api/.env.local` to the same new number.

**`command not found: node` or `psql`, or `node --version` shows something other than v24**
The path line from [Install the tools](#install-the-tools) isn't in effect. Open a new Terminal window, or run `source ~/.zshrc`.

**The web app shows errors or "Network Error" straight after sign-in**
The API isn't running, or it stopped. Check its Terminal window, and test it with the `curl` command from Step 2.

**Sign-in is rejected even with the right password**
Check that `VITE_AUTH_MODE=basic` is set in `easycmdb-web/.env.local`, then stop and restart `npm run dev`. The web app only reads that file when it starts.

**The API says it can't connect to the database**
Check the container is up with `docker-compose ps` in `easycmdb-api`. If it says `exited`, run `docker-compose start`.

**Claude doesn't list the easyCMDB tools**
MCP servers are only loaded when a session starts, so open a new one. Run `claude mcp list`; if a server shows as failed, check that the path to `dist/index.js` is right and that you ran `npm run build`.

**Claude's easyCMDB tools return "fetch failed" or a connection error**
The MCP server is fine but can't reach the API. Start the API (Step 2).

**Claude says a write is forbidden (403)**
That's working as designed: you're using the `viewer` server. Use `easycmdb-admin` for changes.

## A note on safety

Everything in this setup is for local testing only. The demo passwords (`admin`/`admin`, `viewer`/`viewer`, and `easycmdb` for the database) are published in the repositories, the database listens only on your own machine, and none of the demo data is real. Never point the MCP server or these settings at a real environment, and never reuse these passwords anywhere else.

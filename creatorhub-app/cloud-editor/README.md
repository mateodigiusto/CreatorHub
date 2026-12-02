# TheCreatorHub cloud editor

The program that edits videos in the cloud, on the owner's Claude API key, so a creator needs nothing installed.

How it fits together:

1. In the app a creator picks clips (they upload to the `studio-footage` storage bucket) or pastes a link, and presses Run it.
2. The server (`studio` edge function) queues a cloud edit and counts it against that creator's monthly edits.
3. This worker claims the edit, runs Claude Code on it with the editing playbook the server sends, uploads the finished MP4 to storage and reports the cost, which goes on the creator's monthly allowance.
4. The app shows Watch it and Download.

## Run it

Build and start one container on any host that runs Docker (a small always-on machine with 4 GB of memory or more):

```bash
docker build -t creatorhub-editor .
```

```bash
docker run -d --restart unless-stopped --name creatorhub-editor -e STUDIO_URL=https://knlkkdabdhficbzxtffb.supabase.co/functions/v1/studio -e STUDIO_WORKER_SECRET=... -e ANTHROPIC_API_KEY=... creatorhub-editor
```

Settings (environment variables):

| Name | Needed | What it is |
|---|---|---|
| `STUDIO_URL` | yes | The server's address. |
| `STUDIO_WORKER_SECRET` | yes | A long random string. The same value must be saved on the server as the function secret `STUDIO_WORKER_SECRET`. Setting it on the server is what switches cloud editing on in the app. |
| `ANTHROPIC_API_KEY` | yes | The Claude API key the edits are billed to. Give this key its own spending limit in the Claude Console. |
| `STUDIO_EDIT_MODEL` | no | Default `claude-sonnet-5-5`. |
| `STUDIO_JOB_MINUTES` | no | An edit is stopped after this long. Default 90. |

Server-side limits (function secrets): `STUDIO_MONTHLY_EDITS` (cloud edits per creator per month, default 20), `STUDIO_MAX_UPLOAD_MB` (largest clip, default 2000).

## Safety

Each edit runs Claude Code with permissions skipped, on footage and links that come from creators. Keep it in its own container or machine with nothing else on it, and give it only the two secrets above. The worker secret can only claim and close cloud edits; it cannot read workspaces or keys.

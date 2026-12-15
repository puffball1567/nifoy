# One frontend with different backends

The [page](frontend/Home.nif) requests `GET /api/greeting` when you click
**Ask the server**. The response is plain text. Choose the frontend in
[nifoy.nif](nifoy.nif) and run the API separately.

Both servers happen to use Nim. Each has its own build and dependencies.
The `backend` settings tell the frontend where to send development requests
and how to publish assets. You can replace the server with a Laravel API
that returns the same response without changing the page.

## Try a Nim server

Run commands from this example directory with Nifoy on your path. Install
the dependencies for the server you choose. Both examples use port 8080,
so run one at a time.

For [Jazzy Framework](backend/jazzy_server.nim), run

```sh
nim c -r --mm:atomicArc -d:useMalloc backend/jazzy_server.nim
```

For [Prologue](backend/prologue_server.nim), run

```sh
nim c -r -d:usestd backend/prologue_server.nim
```

In a second terminal run `nifoy dev`. Open the development URL under
`/ui/` and click the button. Vite forwards `/api/greeting` to the server
without removing the prefix. The example sets `watch` to `frontend`, so
editing the server does not rebuild the page.

For a production build, run `nifoy build` and open
[the page on the backend](http://127.0.0.1:8080/ui/index.html).
The same server now provides the HTML, JavaScript, and API. Vite is no
longer needed at runtime.

## Connect another server

Run `nifoy init` at the application root or reuse this example. Keep the API
route on the backend, set the proxy target to its development address, and
serve the chosen output directory at the public URL. These are example
mounts you can configure in your app. They are independent of the choice
of React or Solid.

| Backend | Example `outDir` | Example `backend.base` | How to serve the files |
| --- | --- | --- | --- |
| Jazzy Framework | `public/ui` | `/ui/` | Register `Jazzy.serveStatic("public/ui", "/ui")`. |
| Prologue | `public/ui` | `/ui/` | Register `staticFileVirtualPathMiddleware("public/ui", "/ui")`. |
| Laravel | `public/ui` | `/ui/` | Serve the project's `public` directory as the web root. |
| Gin | `public/ui` | `/ui/` | Mount the output directory with `router.Static("/ui", "./public/ui")`. |
| Rails | `public/ui` | `/ui/` | Configure the server to serve files from `public`. |
| Express | `public/ui` | `/ui/` | Use `app.use("/ui", express.static("public/ui"))`. |
| FastAPI | `public/ui` | `/ui/` | Use `app.mount("/ui", StaticFiles(directory="public/ui", html=True))` after building. |
| Django | `frontend_dist/ui` | `/static/ui/` | Include `frontend_dist` in `STATICFILES_DIRS`, then collect and serve static files at `/static/`. |

Use paths relative to the server's working directory when registering a
mount. For a server launched inside `backend/`, for example, use
`outDir` of `backend/public/ui` and mount `public/ui` from the server.

## Render HTML on the backend

Set `backend.manifest` to `(true)` to write `manifest.json` in the output
directory. The current adapters use `index.html` as the entry key. Read
its `file` field and prepend `backend.base` to get the module URL.
For example, `assets/index-ABC.js` becomes `/ui/assets/index-ABC.js`.
Render a `<div id="app"></div>` and a `<script type="module">` with that
URL as its `src`. Include any stylesheets listed in the entry's `css`
array using the same prefix. Read the manifest for each new deployment
so the template picks up the current filenames.

Keep the generated bundle in a separate directory from backend templates
and other files. A build writes its own `index.html` even if the server
uses a template instead. The development proxy runs only during development.
In production, route API requests through your application or web server.

import jazzy

Jazzy.serveStatic("public/ui", "/ui")
Route.get("/api/greeting", proc(ctx: Context) {.async.} =
  ctx.text("Hello from Jazzy Framework!")
)
Jazzy.serve(8080)

import prologue
import prologue/middlewares/staticfilevirtualpath

proc greeting(ctx: Context) {.async.} =
  resp plainTextResponse("Hello from Prologue!")

var app = newApp(settings = newSettings(port = Port(8080)))
app.use(staticFileVirtualPathMiddleware("public/ui", "/ui"))
app.get("/api/greeting", greeting)
app.run()

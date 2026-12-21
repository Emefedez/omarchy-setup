# Small always-on-top helper window with a button that reloads the open R Commander script from disk
# (e.g. after editing it in VSCode). Run after library(Rcmdr).
local({
  reload <- function() {
    f <- Rcmdr:::getRcmdr("logFileName")
    # nothing opened through Archivo > Abrir: use the usual script
    if (is.null(f) || !nzchar(f)) f <- path.expand("~/Documents/Universidad/ESTI/Practica I/script.R")
    if (!file.exists(f)) {
      tcltk::tkmessageBox(title = "Recargar script", icon = "warning", type = "ok",
        message = paste("No se encuentra el script:", f))
      return(invisible())
    }
    Rcmdr:::putRcmdr("logFileName", f)
    log <- Rcmdr:::LogWindow()
    tcltk::tkdelete(log, "1.0", "end")
    tcltk::tkinsert(log, "end", paste(readLines(f, warn = FALSE), collapse = "\n"))
  }
  w <- tcltk::tktoplevel(class = "RcmdrReload")
  tcltk::tkwm.title(w, "Recargar script")
  tcltk::tkpack(tcltk::tkbutton(w, text = "Recargar script", command = reload,
                                padx = 20, pady = 10), padx = 10, pady = 10, fill = "both", expand = TRUE)
})

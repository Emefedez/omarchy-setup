# Make Tcl/Tk controls readable on HiDPI screens: follow the session's GDK_SCALE (2 on the Mac).
library(tcltk)
invisible(tcltk::tcl("tk", "scaling", max(4 / 3, as.numeric(Sys.getenv("GDK_SCALE", "1")))))
# Tktable (built locally for aarch64) gives Rcmdr its scalable spreadsheet data editor
invisible(tcltk::.Tcl("lappend auto_path [file normalize ~/.local/lib]"))
Sys.setenv(LANGUAGE = "es")
options(browser = "xdg-open")
options(Rcmdr = list(plugins = "RcmdrPlugin.TeachStat", check.packages = FALSE, log.font.size = 16))
library(Rcmdr)
# Helper window with a "Recargar script" button (see reload.R)
source("~/.config/rcmdr/reload.R")
# The "View data set" window is placed to the right of the Commander, which is off-screen here:
# force a fixed on-screen position instead.
local({
  fix <- quote(placement <- "+60+60")
  for (w in list(asNamespace("Rcmdr"), as.environment("package:Rcmdr")))
    suppressMessages(trace("showData", tracer = fix, print = FALSE, where = w))
})

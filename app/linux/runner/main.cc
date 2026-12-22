#include "my_application.h"

int main(int argc, char** argv) {
#ifdef GTK_SCHEMA_DIR
  // GLib caches schema locations on first use. A missing FileChooser schema
  // aborts the process before Flutter can report a file picker error.
  g_setenv("GSETTINGS_SCHEMA_DIR", GTK_SCHEMA_DIR, FALSE);
#endif
  g_autoptr(MyApplication) app = my_application_new();
  return g_application_run(G_APPLICATION(app), argc, argv);
}

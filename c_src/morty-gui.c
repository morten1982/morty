#include <gtk/gtk.h>
#include <vte/vte.h>
#include <pango/pango.h>    // 

static void on_child_exited(VteTerminal *terminal, gpointer user_data)
{
  (void)terminal;
  (void)user_data;
  
  gtk_main_quit();
}

int main(int argc, char *argv[])
{
	gtk_init(&argc, &argv);
	
	GtkWidget *window = gtk_window_new(GTK_WINDOW_TOPLEVEL);
  GdkGeometry hints;
  
  hints.min_width = 600;
  hints.min_height = 400;
	
	gtk_window_set_title(GTK_WINDOW(window), "Morty GUI");
  gtk_window_set_resizable(GTK_WINDOW(window), TRUE);
	gtk_window_set_default_size(GTK_WINDOW(window), 1200, 800);
	
  gtk_window_set_geometry_hints(GTK_WINDOW(window), NULL, &hints, GDK_HINT_MIN_SIZE);
  
	GtkWidget *terminal = vte_terminal_new();
  PangoFontDescription *font;
  g_signal_connect(terminal, "child-exited", G_CALLBACK(on_child_exited), NULL);
  
  font = pango_font_description_from_string("Monospace 14");
  vte_terminal_set_font(VTE_TERMINAL(terminal), font);
  pango_font_description_free(font);
	
	gtk_container_add(GTK_CONTAINER(window), terminal);
	
	g_signal_connect(window, "destroy", G_CALLBACK(gtk_main_quit), NULL);
	
	char *child_argv[] = {
		"./m-lua",
		"morty.lua",
		NULL
	};
	
	gint child_pid = vte_terminal_fork_command(VTE_TERMINAL(terminal),
					 "./m-lua",
					 child_argv,
					 NULL,		// Umbegung
					 NULL,		// aktuelles Verzeichnis
					 FALSE,		// kein Login Eintrag
					 FALSE,		// kein wtmp-Eintrag
					 FALSE
					 );
	
	if(child_pid > 0) 
	{
		//g_warning("Morty konnte nicht gestartet werden.");
	}
	
	gtk_widget_show_all(window);
	gtk_main();
	
	return 0;
}

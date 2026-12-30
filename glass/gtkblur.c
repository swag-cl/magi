// SPDX-FileCopyrightText: 2026 Sofía Amaro
// SPDX-License-Identifier: GPL-2.0-or-later

// Firefox and Thunderbird can make their windows translucent, but do not ask KWin to blur
// what is behind them, nor for a title bar to match. This GTK 3 module, named in GTK3_MODULES,
// asks on their behalf. bin/magi-glass writes their styles and the colors of the title bar.

#include <gdk/gdkwayland.h>
#include <gtk/gtk.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "background-effect-client-protocol.h"
#include "palette-client-protocol.h"

static struct ext_background_effect_manager_v1 *manager;
static struct org_kde_kwin_server_decoration_palette_manager *palettes;
static GFileMonitor *monitor;
static int windows = 100;

static void refresh(void);

static void capabilities(void *data, struct ext_background_effect_manager_v1 *effect, uint32_t flags)
{
    (void)data;
    (void)effect;
    (void)flags; // without blur, KWin ignores the region
}

static const struct ext_background_effect_manager_v1_listener effects = {capabilities};

static void found(void *data, struct wl_registry *registry, uint32_t name, const char *interface, uint32_t version)
{
    (void)data;
    (void)version;
    if (strcmp(interface, ext_background_effect_manager_v1_interface.name) == 0) {
        manager = wl_registry_bind(registry, name, &ext_background_effect_manager_v1_interface, 1);
        ext_background_effect_manager_v1_add_listener(manager, &effects, NULL);
        refresh(); // KWin announces it when the effect loads, maybe after the application
    } else if (strcmp(interface, org_kde_kwin_server_decoration_palette_manager_interface.name) == 0) {
        palettes = wl_registry_bind(registry, name, &org_kde_kwin_server_decoration_palette_manager_interface, 1);
    }
}

static void gone(void *data, struct wl_registry *registry, uint32_t name)
{
    (void)data;
    (void)registry;
    (void)name;
}

static const struct wl_registry_listener listener = {found, gone};

static void connect_to_kwin(void)
{
    static gboolean tried = FALSE;
    GdkDisplay *gdk = gdk_display_get_default();
    if (tried || !GDK_IS_WAYLAND_DISPLAY(gdk)) {
        return;
    }
    tried = TRUE;
    // A queue of its own, not to handle the events of the application out of turn.
    struct wl_display *display = gdk_wayland_display_get_wl_display(gdk);
    struct wl_event_queue *queue = wl_display_create_queue(display);
    struct wl_display *wrapper = wl_proxy_create_wrapper(display);
    wl_proxy_set_queue((struct wl_proxy *)wrapper, queue);
    struct wl_registry *registry = wl_display_get_registry(wrapper);
    wl_proxy_wrapper_destroy(wrapper);
    wl_registry_add_listener(registry, &listener, NULL);
    wl_display_roundtrip_queue(display, queue);
    wl_proxy_set_queue((struct wl_proxy *)registry, NULL); // what comes later, with the rest
}

// GKeyFile rejects the nested groups of KDE.
static char *read_key(const char *file, const char *group, const char *key)
{
    char *path = g_build_filename(g_get_user_config_dir(), file, NULL);
    char *text = NULL;
    char *value = NULL;
    if (g_file_get_contents(path, &text, NULL, NULL)) {
        char **lines = g_strsplit(text, "\n", -1);
        const size_t length = strlen(key);
        gboolean inside = FALSE;
        for (char **line = lines; *line && !value; ++line) {
            if (**line == '[') {
                const size_t size = strlen(group);
                inside = strncmp(*line + 1, group, size) == 0 && strcmp(*line + 1 + size, "]") == 0;
            } else if (inside && strncmp(*line, key, length) == 0 && (*line)[length] == '=') {
                value = g_strdup(*line + length + 1);
            }
        }
        g_strfreev(lines);
        g_free(text);
    }
    g_free(path);
    return value;
}

static void release_effect(gpointer effect)
{
    ext_background_effect_surface_v1_destroy(effect);
}

static void release_palette(gpointer palette)
{
    org_kde_kwin_server_decoration_palette_release(palette);
}

// The title bar as translucent as the window, in the color scheme in use.
static void tint(GtkWidget *window)
{
    GdkWindow *gdk = gtk_widget_get_window(window);
    if (!gdk || !gtk_widget_get_mapped(window) || !GDK_IS_WAYLAND_WINDOW(gdk)) {
        return;
    }
    connect_to_kwin();
    if (!palettes) {
        return;
    }
    struct wl_surface *surface = gdk_wayland_window_get_wl_surface(gdk);
    char *scheme = read_key("kdeglobals", "General", "ColorScheme");
    if (surface && scheme) {
        char *name = g_strdup_printf("%s-%d.colors", scheme, windows);
        char *path = g_build_filename(g_get_user_data_dir(), "magi-glass", name, NULL);
        struct org_kde_kwin_server_decoration_palette *palette = g_object_get_data(G_OBJECT(window), "magi-palette");
        if (!palette) {
            palette = org_kde_kwin_server_decoration_palette_manager_create(palettes, surface);
            g_object_set_data_full(G_OBJECT(window), "magi-palette", palette, release_palette);
        }
        org_kde_kwin_server_decoration_palette_set_palette(palette, g_file_test(path, G_FILE_TEST_EXISTS) ? path : "");
        g_free(path);
        g_free(name);
    }
    g_free(scheme);
}

static void forget(GtkWidget *window)
{
    // The surface is new the next time it is shown.
    g_object_set_data(G_OBJECT(window), "magi-palette", NULL);
    g_object_set_data(G_OBJECT(window), "magi-effect", NULL);
}

static void recolor(void)
{
    GList *all = gtk_window_list_toplevels();
    for (GList *item = all; item; item = item->next) {
        if (g_object_get_data(G_OBJECT(item->data), "magi-palette")) {
            tint(item->data);
        }
    }
    g_list_free(all);
}

// Up to Plasma 6.8.4, KWin measures the region of windows that draw their own shadow from the
// frame instead of from the surface.
static gboolean measures_from_frame(void)
{
    static int known = -1;
    if (known < 0) {
        char *output = NULL;
        int major = 0;
        int minor = 0;
        int patch = 0;
        known = g_spawn_command_line_sync("kwin_wayland --version", &output, NULL, NULL, NULL) && output
            && sscanf(output, "kwin %d.%d.%d", &major, &minor, &patch) == 3 && major * 10000 + minor * 100 + patch <= 60804;
        g_free(output);
    }
    return known;
}

// The window without its shadow, and without the corners when they are rounded.
static void blur(GtkWidget *window)
{
    GdkWindow *gdk = gtk_widget_get_window(window);
    GtkWidget *content = gtk_bin_get_child(GTK_BIN(window));
    if (!gdk || !content || !gtk_widget_get_mapped(window) || !GDK_IS_WAYLAND_WINDOW(gdk)) {
        return;
    }
    connect_to_kwin();
    if (!manager) {
        return;
    }
    struct wl_surface *surface = gdk_wayland_window_get_wl_surface(gdk);
    if (!surface) {
        return;
    }
    GtkAllocation box;
    gtk_widget_get_allocation(content, &box);
    if ((box.x || box.y) && measures_from_frame()) {
        box.x = 0;
        box.y = 0;
    }
    const int radius = (gdk_window_get_state(gdk) & GDK_WINDOW_STATE_FULLSCREEN) ? 0 : 10; // as in bin/magi-glass
    struct wl_region *region = wl_compositor_create_region(gdk_wayland_display_get_wl_compositor(gdk_window_get_display(gdk)));
    wl_region_add(region, box.x, box.y + radius, box.width, box.height - 2 * radius);
    for (int row = 0; row < radius; ++row) {
        const double up = radius - row - 0.5;
        const int inset = (int)ceil(radius - sqrt(radius * radius - up * up));
        wl_region_add(region, box.x + inset, box.y + row, box.width - 2 * inset, 1);
        wl_region_add(region, box.x + inset, box.y + box.height - 1 - row, box.width - 2 * inset, 1);
    }
    struct ext_background_effect_surface_v1 *effect = g_object_get_data(G_OBJECT(window), "magi-effect");
    if (!effect) {
        effect = ext_background_effect_manager_v1_get_background_effect(manager, surface);
        g_object_set_data_full(G_OBJECT(window), "magi-effect", effect, release_effect);
    }
    ext_background_effect_surface_v1_set_blur_region(effect, region);
    wl_region_destroy(region);
    gtk_widget_queue_draw(window); // KWin applies it with the next frame
}

static gboolean blur_idle(gpointer window)
{
    g_object_set_data(G_OBJECT(window), "magi-blur", NULL);
    blur(window);
    if (!g_object_get_data(G_OBJECT(window), "magi-palette") && gtk_window_get_type_hint(window) == GDK_WINDOW_TYPE_HINT_NORMAL) {
        tint(window);
    }
    return G_SOURCE_REMOVE;
}

static void later(GtkWidget *window)
{
    if (!g_object_get_data(G_OBJECT(window), "magi-blur")) {
        g_object_set_data(G_OBJECT(window), "magi-blur", GINT_TO_POINTER(1));
        g_idle_add_full(G_PRIORITY_DEFAULT, blur_idle, g_object_ref(window), g_object_unref);
    }
}

static void refresh(void)
{
    GList *all = gtk_window_list_toplevels();
    for (GList *item = all; item; item = item->next) {
        if (g_object_get_data(G_OBJECT(item->data), "magi-glass")) {
            later(item->data);
        }
    }
    g_list_free(all);
}

// The shadow that GTK draws around the window, with the same corners.
static void round_shadow(GdkScreen *screen)
{
    static gboolean done = FALSE;
    if (done) {
        return;
    }
    done = TRUE;
    GtkCssProvider *provider = gtk_css_provider_new();
    gtk_css_provider_load_from_data(provider, "decoration { border-radius: 10px; }", -1, NULL);
    gtk_style_context_add_provider_for_screen(screen, GTK_STYLE_PROVIDER(provider), GTK_STYLE_PROVIDER_PRIORITY_USER + 1);
    g_object_unref(provider);
}

static gboolean on_map(GSignalInvocationHint *hint, guint count, const GValue *values, gpointer data)
{
    (void)hint;
    (void)count;
    (void)data;
    GtkWidget *widget = g_value_get_object(values);
    if (GTK_IS_WINDOW(widget) && gtk_window_get_window_type(GTK_WINDOW(widget)) == GTK_WINDOW_TOPLEVEL && gtk_bin_get_child(GTK_BIN(widget))) {
        round_shadow(gtk_widget_get_screen(widget));
        if (!g_object_get_data(G_OBJECT(widget), "magi-glass")) {
            g_object_set_data(G_OBJECT(widget), "magi-glass", GINT_TO_POINTER(1));
            g_signal_connect_after(widget, "size-allocate", G_CALLBACK(later), NULL);
            g_signal_connect(widget, "unmap", G_CALLBACK(forget), NULL);
        }
        later(widget);
    }
    return TRUE;
}

G_MODULE_EXPORT void gtk_module_init(gint *argc, gchar ***argv)
{
    (void)argc;
    (void)argv;
    const char *program = g_get_prgname();
    if (!program || !(strstr(program, "firefox") || strstr(program, "thunderbird"))) {
        return;
    }
    char *value = read_key("magiglassrc", "Glass", "Windows");
    windows = value ? atoi(value) : 100;
    g_free(value);
    if (windows < 100) {
        g_type_class_unref(g_type_class_ref(GTK_TYPE_WIDGET));
        g_signal_add_emission_hook(g_signal_lookup("map", GTK_TYPE_WIDGET), 0, on_map, NULL, NULL);
        char *path = g_build_filename(g_get_user_config_dir(), "kdeglobals", NULL);
        GFile *file = g_file_new_for_path(path);
        monitor = g_file_monitor_file(file, G_FILE_MONITOR_WATCH_MOVES, NULL, NULL);
        if (monitor) {
            g_signal_connect(monitor, "changed", G_CALLBACK(recolor), NULL);
        }
        g_object_unref(file);
        g_free(path);
    }
}

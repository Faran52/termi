# dmgbuild settings for Termi's install window. Run from the repo root:
#   dmgbuild -s dist/dmg/dmg-settings.py -D app=<Termi.app> -D background=<background.tiff> "Termi <version>" <out.dmg>
# The icon positions must agree with the arrow in background.swift.
import os.path

app = defines["app"]  # noqa: F821 (dmgbuild provides defines)
background = defines["background"]  # noqa: F821

format = "UDZO"
filesystem = "APFS"
files = [app]
symlinks = {"Applications": "/Applications"}
hide_extension = ["Termi.app"]

window_rect = ((200, 120), (660, 420))
icon_size = 104
text_size = 13
show_status_bar = False
show_tab_view = False
show_toolbar = False
show_pathbar = False
show_sidebar = False
default_view = "icon-view"
icon_locations = {
    os.path.basename(app): (180, 226),
    "Applications": (480, 226),
    # Finder shows these when hidden files are shown; park them below the window.
    ".background.tiff": (180, 700),
    ".fseventsd": (330, 700),
    ".DS_Store": (480, 700),
}

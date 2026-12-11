% TERMI(5) Version @@VERSION@@ | Termi terminal emulator configuration file

# NAME

**termi** - Termi terminal emulator configuration file

# DESCRIPTION

To configure Termi, edit the configuration file, `settings.json`. It must be placed at `$XDG_CONFIG_HOME/termi/settings.json`,
which defaults to `~/.config/termi/settings.json` if the
[XDG environment is not set](https://specifications.freedesktop.org/basedir-spec/basedir-spec-latest.html).

**If you are using macOS, the configuration file can also be placed at
`$HOME/Library/Application Support/com.faran52.termi/settings.json`.** This is the
default configuration location for macOS. It will be searched before any of the
XDG environment locations listed above.

An old key=value `config.termi` (or `config`) in either location, with no
`settings.json` beside it, is converted into `settings.json` once and deleted.

The file is JSON with comments: `//` and `/* */` comments and trailing commas
are allowed. Each key is an option name. An array gives an option that can be
repeated once per element, an object gives `name=value` pairs, and `null`
resets an option to its default. For example:

    {
      // Each key is an option name.
      "background": "282c34",
      "foreground": "ffffff",

      "keybind": ["ctrl+z=close_surface", "ctrl+d=new_split:right"],

      // Colors can be changed by setting the 16 colors of `palette`.
      "palette": {
        "0": "#1d2021", "8": "#7c6f64",  // black
        "1": "#cc241d", "9": "#fb4934",  // red
        "2": "#98971a", "10": "#b8bb26", // green
        "3": "#d79921", "11": "#fabd2f", // yellow
        "4": "#458588", "12": "#83a598", // blue
        "5": "#b16286", "13": "#d3869b", // purple
        "6": "#689d6a", "14": "#8ec07c", // aqua
        "7": "#a89984", "15": "#fbf1c7", // white
      },
    }

Files named with `config-file` and theme files keep the key=value format
(`key = value` per line, `#` comments).

You can view all available configuration options and their documentation by
executing the command `termi +show-config --default --docs`. Note that this will
output the full default configuration with docs to stdout, so you may want to
pipe that through a pager, an editor, etc.

Note: `+show-config` prints the key=value format, and you'll see a lot of blank
configurations like `font-family =`. That is how it shows a key at its default
(no value); in settings.json the same is `"font-family": null`.

You can also see and read all available configuration options in the source
Config structure. The available keys are the keys verbatim, and their possible
values are typically documented in the comments. You also can search for
the public config files of many Termi users for examples and inspiration.

## Configuration Errors

If your configuration file has any errors, Termi does its best to ignore
them and move on. Configuration errors will be logged.

## Debugging Configuration

You can verify that configuration is being properly loaded by looking at the
debug output of Termi.

In the debug output, you should see in the first 20 lines or so messages about
loading (or not loading) a configuration file, as well as any errors it may have
encountered. Configuration errors are also shown in a dedicated window on both
macOS and Linux (GTK). Termi does not treat configuration errors as fatal and
will fall back to default values for erroneous keys.

You can also view the full configuration Termi is loading using `termi
+show-config` from the command-line. Use the `--help` flag to additional options
for that command.

## Logging

Termi can write logs to a number of destinations. On all platforms, logging to
`stderr` is available. Depending on the platform and how Termi was launched,
logs sent to `stderr` may be stored by the system and made available for later
retrieval.

On Linux if Termi is launched by the default `systemd` user service, you can use
`journald` to see Termi's logs: `journalctl --user --unit app-com.faran52.termi.service`.

On macOS logging to the macOS unified log is available and enabled by default.
--Use the system `log` CLI to view Termi's logs: `sudo log stream --level debug
--predicate 'subsystem=="com.faran52.termi"'`.

Termi's logging can be configured in two ways. The first is by what
optimization level Termi is compiled with. If Termi is compiled with `Debug`
optimizations debug logs will be output to `stderr`. If Termi is compiled with
any other optimization the debug logs will not be output to `stderr`.

Termi also checks the `TERMI_LOG` environment variable. It can be used
to control which destinations receive logs. Termi currently defines two
destinations:

- `stderr` - logging to `stderr`.
- `macos` - logging to macOS's unified log (has no effect on non-macOS platforms).

Combine values with a comma to enable multiple destinations. Prefix a
destination with `no-` to disable it. Enabling and disabling destinations
can be done at the same time. Setting `TERMI_LOG` to `true` will enable all
destinations. Setting `TERMI_LOG` to `false` will disable all destinations.

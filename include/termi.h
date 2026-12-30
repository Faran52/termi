// Termi's internal embedder API, a.k.a. "libtermi-internal".
//
// The only consumer of this API is the macOS app, and while it is fairly
// comprehensive, it is tailored to the needs of the macOS app and not designed
// for external use, hence why most functions are undocumented and some are
// macOS-specific (e.g. ones dealing with the Metal graphics API).
// 
// External embedders should instead use `libtermi-vt` or other related
// packages, which are extensively documented and designed from the ground up
// to be used in other software. Header files for which can be found in
// `include/termi/`.
#ifndef TERMI_H
#define TERMI_H

#ifdef __cplusplus
extern "C" {
#endif

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef _MSC_VER
#include <BaseTsd.h>
typedef SSIZE_T ssize_t;
#else
#include <sys/types.h>
#endif

//-------------------------------------------------------------------
// Macros

#define TERMI_SUCCESS 0

// Symbol visibility for shared library builds. On Windows, functions
// are exported from the DLL when building and imported when consuming.
// On other platforms with GCC/Clang, functions are marked with default
// visibility so they remain accessible when the library is built with
// -fvisibility=hidden. For static library builds, define TERMI_STATIC
// before including this header to make this a no-op.
#ifndef TERMI_API
#if defined(TERMI_STATIC)
  #define TERMI_API
#elif defined(_WIN32) || defined(_WIN64)
  #ifdef TERMI_BUILD_SHARED
    #define TERMI_API __declspec(dllexport)
  #else
    #define TERMI_API __declspec(dllimport)
  #endif
#elif defined(__GNUC__) && __GNUC__ >= 4
  #define TERMI_API __attribute__((visibility("default")))
#else
  #define TERMI_API
#endif
#endif

//-------------------------------------------------------------------
// Types

// Opaque types
typedef void* termi_app_t;
typedef void* termi_config_t;
typedef void* termi_surface_t;
typedef void* termi_inspector_t;

// All the types below are fully defined and must be kept in sync with
// their Zig counterparts. Any changes to these types MUST have an associated
// Zig change.
typedef enum {
  TERMI_PLATFORM_INVALID,
  TERMI_PLATFORM_MACOS,
} termi_platform_e;

typedef enum {
  TERMI_CLIPBOARD_STANDARD,
  TERMI_CLIPBOARD_SELECTION,
  TERMI_CLIPBOARD_PRIMARY,
} termi_clipboard_e;

// One representation of clipboard contents. The data is binary-safe with
// an explicit length; it is not necessarily null-terminated.
typedef struct {
  const char *mime;
  const char *data;
  size_t len;
} termi_clipboard_content_s;

// The payload for completing a clipboard read request. See
// termi_surface_complete_clipboard_request.
typedef struct {
  const termi_clipboard_content_s *contents;
  size_t contents_len;
  const char *const *available;
  size_t available_len;
  bool confirmed;
  bool remember;
} termi_clipboard_complete_s;

// The payload of a clipboard read confirmation request: the would-be
// completion contents plus the information shown in the permission
// prompt. See termi_runtime_confirm_read_clipboard_cb.
typedef struct {
  const termi_clipboard_content_s *contents;
  size_t contents_len;
  const char *const *available;
  size_t available_len;
  const char *name;
  bool can_remember;
} termi_clipboard_confirm_s;

typedef enum {
  TERMI_CLIPBOARD_REQUEST_PASTE,
  TERMI_CLIPBOARD_REQUEST_OSC_52_READ,
  TERMI_CLIPBOARD_REQUEST_OSC_52_WRITE,
  TERMI_CLIPBOARD_REQUEST_KITTY_READ,
  TERMI_CLIPBOARD_REQUEST_KITTY_WRITE,
  TERMI_CLIPBOARD_REQUEST_LIST,
} termi_clipboard_request_e;

// apprt.ClipboardReadResult
typedef enum {
  TERMI_CLIPBOARD_READ_STARTED,
  TERMI_CLIPBOARD_READ_UNAVAILABLE,
  TERMI_CLIPBOARD_READ_UNSUPPORTED,
} termi_clipboard_read_result_e;

typedef enum {
  TERMI_MOUSE_RELEASE,
  TERMI_MOUSE_PRESS,
} termi_input_mouse_state_e;

typedef enum {
  TERMI_MOUSE_UNKNOWN,
  TERMI_MOUSE_LEFT,
  TERMI_MOUSE_RIGHT,
  TERMI_MOUSE_MIDDLE,
  TERMI_MOUSE_FOUR,
  TERMI_MOUSE_FIVE,
  TERMI_MOUSE_SIX,
  TERMI_MOUSE_SEVEN,
  TERMI_MOUSE_EIGHT,
  TERMI_MOUSE_NINE,
  TERMI_MOUSE_TEN,
  TERMI_MOUSE_ELEVEN,
} termi_input_mouse_button_e;

typedef enum {
  TERMI_MOUSE_MOMENTUM_NONE,
  TERMI_MOUSE_MOMENTUM_BEGAN,
  TERMI_MOUSE_MOMENTUM_STATIONARY,
  TERMI_MOUSE_MOMENTUM_CHANGED,
  TERMI_MOUSE_MOMENTUM_ENDED,
  TERMI_MOUSE_MOMENTUM_CANCELLED,
  TERMI_MOUSE_MOMENTUM_MAY_BEGIN,
} termi_input_mouse_momentum_e;

typedef enum {
  TERMI_COLOR_SCHEME_LIGHT = 0,
  TERMI_COLOR_SCHEME_DARK = 1,
} termi_color_scheme_e;

// This is a packed struct (see src/input/mouse.zig) but the C standard
// afaik doesn't let us reliably define packed structs so we build it up
// from scratch.
typedef int termi_input_scroll_mods_t;

typedef enum {
  TERMI_MODS_NONE = 0,
  TERMI_MODS_SHIFT = 1 << 0,
  TERMI_MODS_CTRL = 1 << 1,
  TERMI_MODS_ALT = 1 << 2,
  TERMI_MODS_SUPER = 1 << 3,
  TERMI_MODS_CAPS = 1 << 4,
  TERMI_MODS_NUM = 1 << 5,
  TERMI_MODS_SHIFT_RIGHT = 1 << 6,
  TERMI_MODS_CTRL_RIGHT = 1 << 7,
  TERMI_MODS_ALT_RIGHT = 1 << 8,
  TERMI_MODS_SUPER_RIGHT = 1 << 9,
} termi_input_mods_e;

typedef enum {
  TERMI_BINDING_FLAGS_CONSUMED = 1 << 0,
  TERMI_BINDING_FLAGS_ALL = 1 << 1,
  TERMI_BINDING_FLAGS_GLOBAL = 1 << 2,
  TERMI_BINDING_FLAGS_PERFORMABLE = 1 << 3,
} termi_binding_flags_e;

typedef enum {
  TERMI_ACTION_RELEASE,
  TERMI_ACTION_PRESS,
  TERMI_ACTION_REPEAT,
} termi_input_action_e;

// Based on: https://www.w3.org/TR/uievents-code/
typedef enum {
  TERMI_KEY_UNIDENTIFIED,

  // "Writing System Keys" § 3.1.1
  TERMI_KEY_BACKQUOTE,
  TERMI_KEY_BACKSLASH,
  TERMI_KEY_BRACKET_LEFT,
  TERMI_KEY_BRACKET_RIGHT,
  TERMI_KEY_COMMA,
  TERMI_KEY_DIGIT_0,
  TERMI_KEY_DIGIT_1,
  TERMI_KEY_DIGIT_2,
  TERMI_KEY_DIGIT_3,
  TERMI_KEY_DIGIT_4,
  TERMI_KEY_DIGIT_5,
  TERMI_KEY_DIGIT_6,
  TERMI_KEY_DIGIT_7,
  TERMI_KEY_DIGIT_8,
  TERMI_KEY_DIGIT_9,
  TERMI_KEY_EQUAL,
  TERMI_KEY_INTL_BACKSLASH,
  TERMI_KEY_INTL_RO,
  TERMI_KEY_INTL_YEN,
  TERMI_KEY_A,
  TERMI_KEY_B,
  TERMI_KEY_C,
  TERMI_KEY_D,
  TERMI_KEY_E,
  TERMI_KEY_F,
  TERMI_KEY_G,
  TERMI_KEY_H,
  TERMI_KEY_I,
  TERMI_KEY_J,
  TERMI_KEY_K,
  TERMI_KEY_L,
  TERMI_KEY_M,
  TERMI_KEY_N,
  TERMI_KEY_O,
  TERMI_KEY_P,
  TERMI_KEY_Q,
  TERMI_KEY_R,
  TERMI_KEY_S,
  TERMI_KEY_T,
  TERMI_KEY_U,
  TERMI_KEY_V,
  TERMI_KEY_W,
  TERMI_KEY_X,
  TERMI_KEY_Y,
  TERMI_KEY_Z,
  TERMI_KEY_MINUS,
  TERMI_KEY_PERIOD,
  TERMI_KEY_QUOTE,
  TERMI_KEY_SEMICOLON,
  TERMI_KEY_SLASH,

  // "Functional Keys" § 3.1.2
  TERMI_KEY_ALT_LEFT,
  TERMI_KEY_ALT_RIGHT,
  TERMI_KEY_BACKSPACE,
  TERMI_KEY_CAPS_LOCK,
  TERMI_KEY_CONTEXT_MENU,
  TERMI_KEY_CONTROL_LEFT,
  TERMI_KEY_CONTROL_RIGHT,
  TERMI_KEY_ENTER,
  TERMI_KEY_META_LEFT,
  TERMI_KEY_META_RIGHT,
  TERMI_KEY_SHIFT_LEFT,
  TERMI_KEY_SHIFT_RIGHT,
  TERMI_KEY_SPACE,
  TERMI_KEY_TAB,
  TERMI_KEY_CONVERT,
  TERMI_KEY_KANA_MODE,
  TERMI_KEY_NON_CONVERT,

  // "Control Pad Section" § 3.2
  TERMI_KEY_DELETE,
  TERMI_KEY_END,
  TERMI_KEY_HELP,
  TERMI_KEY_HOME,
  TERMI_KEY_INSERT,
  TERMI_KEY_PAGE_DOWN,
  TERMI_KEY_PAGE_UP,

  // "Arrow Pad Section" § 3.3
  TERMI_KEY_ARROW_DOWN,
  TERMI_KEY_ARROW_LEFT,
  TERMI_KEY_ARROW_RIGHT,
  TERMI_KEY_ARROW_UP,

  // "Numpad Section" § 3.4
  TERMI_KEY_NUM_LOCK,
  TERMI_KEY_NUMPAD_0,
  TERMI_KEY_NUMPAD_1,
  TERMI_KEY_NUMPAD_2,
  TERMI_KEY_NUMPAD_3,
  TERMI_KEY_NUMPAD_4,
  TERMI_KEY_NUMPAD_5,
  TERMI_KEY_NUMPAD_6,
  TERMI_KEY_NUMPAD_7,
  TERMI_KEY_NUMPAD_8,
  TERMI_KEY_NUMPAD_9,
  TERMI_KEY_NUMPAD_ADD,
  TERMI_KEY_NUMPAD_BACKSPACE,
  TERMI_KEY_NUMPAD_CLEAR,
  TERMI_KEY_NUMPAD_CLEAR_ENTRY,
  TERMI_KEY_NUMPAD_COMMA,
  TERMI_KEY_NUMPAD_DECIMAL,
  TERMI_KEY_NUMPAD_DIVIDE,
  TERMI_KEY_NUMPAD_ENTER,
  TERMI_KEY_NUMPAD_EQUAL,
  TERMI_KEY_NUMPAD_MEMORY_ADD,
  TERMI_KEY_NUMPAD_MEMORY_CLEAR,
  TERMI_KEY_NUMPAD_MEMORY_RECALL,
  TERMI_KEY_NUMPAD_MEMORY_STORE,
  TERMI_KEY_NUMPAD_MEMORY_SUBTRACT,
  TERMI_KEY_NUMPAD_MULTIPLY,
  TERMI_KEY_NUMPAD_PAREN_LEFT,
  TERMI_KEY_NUMPAD_PAREN_RIGHT,
  TERMI_KEY_NUMPAD_SUBTRACT,
  TERMI_KEY_NUMPAD_SEPARATOR,
  TERMI_KEY_NUMPAD_UP,
  TERMI_KEY_NUMPAD_DOWN,
  TERMI_KEY_NUMPAD_RIGHT,
  TERMI_KEY_NUMPAD_LEFT,
  TERMI_KEY_NUMPAD_BEGIN,
  TERMI_KEY_NUMPAD_HOME,
  TERMI_KEY_NUMPAD_END,
  TERMI_KEY_NUMPAD_INSERT,
  TERMI_KEY_NUMPAD_DELETE,
  TERMI_KEY_NUMPAD_PAGE_UP,
  TERMI_KEY_NUMPAD_PAGE_DOWN,

  // "Function Section" § 3.5
  TERMI_KEY_ESCAPE,
  TERMI_KEY_F1,
  TERMI_KEY_F2,
  TERMI_KEY_F3,
  TERMI_KEY_F4,
  TERMI_KEY_F5,
  TERMI_KEY_F6,
  TERMI_KEY_F7,
  TERMI_KEY_F8,
  TERMI_KEY_F9,
  TERMI_KEY_F10,
  TERMI_KEY_F11,
  TERMI_KEY_F12,
  TERMI_KEY_F13,
  TERMI_KEY_F14,
  TERMI_KEY_F15,
  TERMI_KEY_F16,
  TERMI_KEY_F17,
  TERMI_KEY_F18,
  TERMI_KEY_F19,
  TERMI_KEY_F20,
  TERMI_KEY_F21,
  TERMI_KEY_F22,
  TERMI_KEY_F23,
  TERMI_KEY_F24,
  TERMI_KEY_F25,
  TERMI_KEY_FN,
  TERMI_KEY_FN_LOCK,
  TERMI_KEY_PRINT_SCREEN,
  TERMI_KEY_SCROLL_LOCK,
  TERMI_KEY_PAUSE,

  // "Media Keys" § 3.6
  TERMI_KEY_BROWSER_BACK,
  TERMI_KEY_BROWSER_FAVORITES,
  TERMI_KEY_BROWSER_FORWARD,
  TERMI_KEY_BROWSER_HOME,
  TERMI_KEY_BROWSER_REFRESH,
  TERMI_KEY_BROWSER_SEARCH,
  TERMI_KEY_BROWSER_STOP,
  TERMI_KEY_EJECT,
  TERMI_KEY_LAUNCH_APP_1,
  TERMI_KEY_LAUNCH_APP_2,
  TERMI_KEY_LAUNCH_MAIL,
  TERMI_KEY_MEDIA_PLAY_PAUSE,
  TERMI_KEY_MEDIA_SELECT,
  TERMI_KEY_MEDIA_STOP,
  TERMI_KEY_MEDIA_TRACK_NEXT,
  TERMI_KEY_MEDIA_TRACK_PREVIOUS,
  TERMI_KEY_POWER,
  TERMI_KEY_SLEEP,
  TERMI_KEY_AUDIO_VOLUME_DOWN,
  TERMI_KEY_AUDIO_VOLUME_MUTE,
  TERMI_KEY_AUDIO_VOLUME_UP,
  TERMI_KEY_WAKE_UP,

  // "Legacy, Non-standard, and Special Keys" § 3.7
  TERMI_KEY_COPY,
  TERMI_KEY_CUT,
  TERMI_KEY_PASTE,
} termi_input_key_e;

typedef struct {
  termi_input_action_e action;
  termi_input_mods_e mods;
  termi_input_mods_e consumed_mods;
  uint32_t keycode;
  const char* text;
  uint32_t unshifted_codepoint;
  bool composing;
} termi_input_key_s;

typedef enum {
  TERMI_TRIGGER_PHYSICAL,
  TERMI_TRIGGER_UNICODE,
  TERMI_TRIGGER_CATCH_ALL,
} termi_input_trigger_tag_e;

typedef union {
  termi_input_key_e physical;
  uint32_t unicode;
  // catch_all has no payload
} termi_input_trigger_key_u;

typedef struct {
  termi_input_trigger_tag_e tag;
  termi_input_trigger_key_u key;
  termi_input_mods_e mods;
} termi_input_trigger_s;

typedef struct {
  const char* action_key;
  const char* action;
  const char* title;
  const char* description;
} termi_command_s;

typedef enum {
  TERMI_BUILD_MODE_DEBUG,
  TERMI_BUILD_MODE_RELEASE_SAFE,
  TERMI_BUILD_MODE_RELEASE_FAST,
  TERMI_BUILD_MODE_RELEASE_SMALL,
} termi_build_mode_e;

typedef struct {
  termi_build_mode_e build_mode;
  const char* version;
  uintptr_t version_len;
} termi_info_s;

typedef struct {
  const char* message;
} termi_diagnostic_s;

typedef struct {
  const char* ptr;
  uintptr_t len;
  bool sentinel;
} termi_string_s;

typedef struct {
  double tl_px_x;
  double tl_px_y;
  uint32_t offset_start;
  uint32_t offset_len;
  const char* text;
  uintptr_t text_len;
} termi_text_s;

typedef enum {
  TERMI_POINT_ACTIVE,
  TERMI_POINT_VIEWPORT,
  TERMI_POINT_SCREEN,
  TERMI_POINT_SURFACE,
} termi_point_tag_e;

typedef enum {
  TERMI_POINT_COORD_EXACT,
  TERMI_POINT_COORD_TOP_LEFT,
  TERMI_POINT_COORD_BOTTOM_RIGHT,
} termi_point_coord_e;

typedef struct {
  termi_point_tag_e tag;
  termi_point_coord_e coord;
  uint32_t x;
  uint32_t y;
} termi_point_s;

typedef struct {
  termi_point_s top_left;
  termi_point_s bottom_right;
  bool rectangle;
} termi_selection_s;

typedef struct {
  const char* key;
  const char* value;
} termi_env_var_s;

typedef struct {
  void* nsview;
} termi_platform_macos_s;

typedef union {
  termi_platform_macos_s macos;
} termi_platform_u;

typedef enum {
  TERMI_SURFACE_CONTEXT_WINDOW = 0,
  TERMI_SURFACE_CONTEXT_TAB = 1,
  TERMI_SURFACE_CONTEXT_SPLIT = 2,
} termi_surface_context_e;

typedef struct {
  termi_platform_e platform_tag;
  termi_platform_u platform;
  void* userdata;
  double scale_factor;
  float font_size;
  const char* working_directory;
  const char* command;
  termi_env_var_s* env_vars;
  size_t env_var_count;
  const char* initial_input;
  bool wait_after_command;
  termi_surface_context_e context;
} termi_surface_config_s;

typedef struct {
  uint16_t columns;
  uint16_t rows;
  uint32_t width_px;
  uint32_t height_px;
  uint32_t cell_width_px;
  uint32_t cell_height_px;
} termi_surface_size_s;

// Config types

// config.Path
typedef struct {
  const char* path;
  bool optional;
} termi_config_path_s;

// config.Color
typedef struct {
  uint8_t r;
  uint8_t g;
  uint8_t b;
} termi_config_color_s;

// config.ColorList
typedef struct {
  const termi_config_color_s* colors;
  size_t len;
} termi_config_color_list_s;

// config.RepeatableCommand
typedef struct {
  const termi_command_s* commands;
  size_t len;
} termi_config_command_list_s;

// config.Palette
typedef struct {
  termi_config_color_s colors[256];
} termi_config_palette_s;

// config.QuickTerminalSize
typedef enum {
  TERMI_QUICK_TERMINAL_SIZE_NONE,
  TERMI_QUICK_TERMINAL_SIZE_PERCENTAGE,
  TERMI_QUICK_TERMINAL_SIZE_PIXELS,
} termi_quick_terminal_size_tag_e;

typedef union {
  float percentage;
  uint32_t pixels;
} termi_quick_terminal_size_value_u;

typedef struct {
  termi_quick_terminal_size_tag_e tag;
  termi_quick_terminal_size_value_u value;
} termi_quick_terminal_size_s;

typedef struct {
  termi_quick_terminal_size_s primary;
  termi_quick_terminal_size_s secondary;
} termi_config_quick_terminal_size_s;

// config.Fullscreen
typedef enum {
  TERMI_CONFIG_FULLSCREEN_FALSE,
  TERMI_CONFIG_FULLSCREEN_TRUE,
  TERMI_CONFIG_FULLSCREEN_NON_NATIVE,
  TERMI_CONFIG_FULLSCREEN_NON_NATIVE_VISIBLE_MENU,
  TERMI_CONFIG_FULLSCREEN_NON_NATIVE_PADDED_NOTCH,
} termi_config_fullscreen_e;

// apprt.Target.Key
typedef enum {
  TERMI_TARGET_APP,
  TERMI_TARGET_SURFACE,
} termi_target_tag_e;

typedef union {
  termi_surface_t surface;
} termi_target_u;

typedef struct {
  termi_target_tag_e tag;
  termi_target_u target;
} termi_target_s;

// apprt.action.SplitDirection
typedef enum {
  TERMI_SPLIT_DIRECTION_RIGHT,
  TERMI_SPLIT_DIRECTION_DOWN,
  TERMI_SPLIT_DIRECTION_LEFT,
  TERMI_SPLIT_DIRECTION_UP,
} termi_action_split_direction_e;

// apprt.action.GotoSplit
typedef enum {
  TERMI_GOTO_SPLIT_PREVIOUS,
  TERMI_GOTO_SPLIT_NEXT,
  TERMI_GOTO_SPLIT_UP,
  TERMI_GOTO_SPLIT_LEFT,
  TERMI_GOTO_SPLIT_DOWN,
  TERMI_GOTO_SPLIT_RIGHT,
} termi_action_goto_split_e;

// apprt.action.GotoWindow
typedef enum {
  TERMI_GOTO_WINDOW_PREVIOUS,
  TERMI_GOTO_WINDOW_NEXT,
} termi_action_goto_window_e;

// apprt.action.ResizeSplit.Direction
typedef enum {
  TERMI_RESIZE_SPLIT_UP,
  TERMI_RESIZE_SPLIT_DOWN,
  TERMI_RESIZE_SPLIT_LEFT,
  TERMI_RESIZE_SPLIT_RIGHT,
} termi_action_resize_split_direction_e;

// apprt.action.ResizeSplit
typedef struct {
  uint16_t amount;
  termi_action_resize_split_direction_e direction;
} termi_action_resize_split_s;

// apprt.action.MoveTab
typedef struct {
  ssize_t amount;
} termi_action_move_tab_s;

// apprt.action.GotoTab
typedef enum {
  TERMI_GOTO_TAB_PREVIOUS = -1,
  TERMI_GOTO_TAB_NEXT = -2,
  TERMI_GOTO_TAB_LAST = -3,
} termi_action_goto_tab_e;

// apprt.action.Fullscreen
typedef enum {
  TERMI_FULLSCREEN_NATIVE,
  TERMI_FULLSCREEN_MACOS_NON_NATIVE,
  TERMI_FULLSCREEN_MACOS_NON_NATIVE_VISIBLE_MENU,
  TERMI_FULLSCREEN_MACOS_NON_NATIVE_PADDED_NOTCH,
} termi_action_fullscreen_e;

// apprt.action.FloatWindow
typedef enum {
  TERMI_FLOAT_WINDOW_ON,
  TERMI_FLOAT_WINDOW_OFF,
  TERMI_FLOAT_WINDOW_TOGGLE,
} termi_action_float_window_e;

// apprt.action.SecureInput
typedef enum {
  TERMI_SECURE_INPUT_ON,
  TERMI_SECURE_INPUT_OFF,
  TERMI_SECURE_INPUT_TOGGLE,
} termi_action_secure_input_e;

// apprt.action.Inspector
typedef enum {
  TERMI_INSPECTOR_TOGGLE,
  TERMI_INSPECTOR_SHOW,
  TERMI_INSPECTOR_HIDE,
} termi_action_inspector_e;

// apprt.action.ExportTerminalIO.C
typedef struct {
  const char* contents;
  size_t len;
} termi_action_export_terminal_io_s;

// apprt.action.QuitTimer
typedef enum {
  TERMI_QUIT_TIMER_START,
  TERMI_QUIT_TIMER_STOP,
} termi_action_quit_timer_e;

// apprt.action.Readonly
typedef enum {
  TERMI_READONLY_OFF,
  TERMI_READONLY_ON,
} termi_action_readonly_e;

// apprt.action.DesktopNotification.C
typedef struct {
  const char* title;
  const char* body;
} termi_action_desktop_notification_s;

// apprt.action.SetTitle.C
typedef struct {
  const char* title;
} termi_action_set_title_s;

// apprt.action.PromptTitle
typedef enum {
  TERMI_PROMPT_TITLE_SURFACE,
  TERMI_PROMPT_TITLE_TAB,
  TERMI_PROMPT_TITLE_WINDOW,
} termi_action_prompt_title_e;

// apprt.action.Pwd.C
typedef struct {
  const char* pwd;
} termi_action_pwd_s;

// apprt.action.CommandHeader.C
typedef struct {
  // Empty to hide the header.
  const char* command;
} termi_action_command_header_s;

// apprt.action.OpenConfig
typedef enum {
  // Open the config in the OS default editor.
  TERMI_ACTION_OPEN_CONFIG_OS_OPEN,
  // Open the config in a new window using $EDITOR or $VISUAL
  TERMI_ACTION_OPEN_CONFIG_NEW_WINDOW,
} termi_action_open_config_e;

// terminal.MouseShape
typedef enum {
  TERMI_MOUSE_SHAPE_DEFAULT,
  TERMI_MOUSE_SHAPE_CONTEXT_MENU,
  TERMI_MOUSE_SHAPE_HELP,
  TERMI_MOUSE_SHAPE_POINTER,
  TERMI_MOUSE_SHAPE_PROGRESS,
  TERMI_MOUSE_SHAPE_WAIT,
  TERMI_MOUSE_SHAPE_CELL,
  TERMI_MOUSE_SHAPE_CROSSHAIR,
  TERMI_MOUSE_SHAPE_TEXT,
  TERMI_MOUSE_SHAPE_VERTICAL_TEXT,
  TERMI_MOUSE_SHAPE_ALIAS,
  TERMI_MOUSE_SHAPE_COPY,
  TERMI_MOUSE_SHAPE_MOVE,
  TERMI_MOUSE_SHAPE_NO_DROP,
  TERMI_MOUSE_SHAPE_NOT_ALLOWED,
  TERMI_MOUSE_SHAPE_GRAB,
  TERMI_MOUSE_SHAPE_GRABBING,
  TERMI_MOUSE_SHAPE_ALL_SCROLL,
  TERMI_MOUSE_SHAPE_COL_RESIZE,
  TERMI_MOUSE_SHAPE_ROW_RESIZE,
  TERMI_MOUSE_SHAPE_N_RESIZE,
  TERMI_MOUSE_SHAPE_E_RESIZE,
  TERMI_MOUSE_SHAPE_S_RESIZE,
  TERMI_MOUSE_SHAPE_W_RESIZE,
  TERMI_MOUSE_SHAPE_NE_RESIZE,
  TERMI_MOUSE_SHAPE_NW_RESIZE,
  TERMI_MOUSE_SHAPE_SE_RESIZE,
  TERMI_MOUSE_SHAPE_SW_RESIZE,
  TERMI_MOUSE_SHAPE_EW_RESIZE,
  TERMI_MOUSE_SHAPE_NS_RESIZE,
  TERMI_MOUSE_SHAPE_NESW_RESIZE,
  TERMI_MOUSE_SHAPE_NWSE_RESIZE,
  TERMI_MOUSE_SHAPE_ZOOM_IN,
  TERMI_MOUSE_SHAPE_ZOOM_OUT,
} termi_action_mouse_shape_e;

// apprt.action.MouseVisibility
typedef enum {
  TERMI_MOUSE_VISIBLE,
  TERMI_MOUSE_HIDDEN,
} termi_action_mouse_visibility_e;

// apprt.action.MouseOverLink
typedef struct {
  const char* url;
  size_t len;
} termi_action_mouse_over_link_s;

// apprt.action.SizeLimit
typedef struct {
  uint32_t min_width;
  uint32_t min_height;
  uint32_t max_width;
  uint32_t max_height;
} termi_action_size_limit_s;

// apprt.action.InitialSize
typedef struct {
  uint32_t width;
  uint32_t height;
} termi_action_initial_size_s;

// apprt.action.ResizeWindow
typedef struct {
  uint32_t width;
  uint32_t height;
} termi_action_resize_window_s;

// apprt.action.CellSize
typedef struct {
  uint32_t width;
  uint32_t height;
} termi_action_cell_size_s;

// renderer.Health
typedef enum {
  TERMI_RENDERER_HEALTH_HEALTHY,
  TERMI_RENDERER_HEALTH_UNHEALTHY,
} termi_action_renderer_health_e;

// apprt.action.KeySequence
typedef struct {
  bool active;
  termi_input_trigger_s trigger;
} termi_action_key_sequence_s;

// apprt.action.KeyTable.Tag
typedef enum {
  TERMI_KEY_TABLE_ACTIVATE,
  TERMI_KEY_TABLE_DEACTIVATE,
  TERMI_KEY_TABLE_DEACTIVATE_ALL,
} termi_action_key_table_tag_e;

// apprt.action.KeyTable.CValue
typedef union {
  struct {
    const char *name;
    size_t len;
  } activate;
} termi_action_key_table_u;

// apprt.action.KeyTable.C
typedef struct {
  termi_action_key_table_tag_e tag;
  termi_action_key_table_u value;
} termi_action_key_table_s;

// apprt.action.ColorKind
typedef enum {
  TERMI_ACTION_COLOR_KIND_FOREGROUND = -1,
  TERMI_ACTION_COLOR_KIND_BACKGROUND = -2,
  TERMI_ACTION_COLOR_KIND_CURSOR = -3,
} termi_action_color_kind_e;

// apprt.action.ColorChange
typedef struct {
  termi_action_color_kind_e kind;
  uint8_t r;
  uint8_t g;
  uint8_t b;
} termi_action_color_change_s;

// apprt.action.ConfigChange
typedef struct {
  termi_config_t config;
} termi_action_config_change_s;

// apprt.action.ReloadConfig
typedef struct {
  bool soft;
} termi_action_reload_config_s;

// apprt.action.OpenUrlKind
typedef enum {
  TERMI_ACTION_OPEN_URL_KIND_UNKNOWN,
  TERMI_ACTION_OPEN_URL_KIND_TEXT,
  TERMI_ACTION_OPEN_URL_KIND_HTML,
  TERMI_ACTION_OPEN_URL_KIND_OSC8,
} termi_action_open_url_kind_e;

// apprt.action.OpenUrl.C
typedef struct {
  termi_action_open_url_kind_e kind;
  const char* url;
  uintptr_t len;
} termi_action_open_url_s;

// apprt.action.CloseTabMode
typedef enum {
  TERMI_ACTION_CLOSE_TAB_MODE_THIS,
  TERMI_ACTION_CLOSE_TAB_MODE_OTHER,
  TERMI_ACTION_CLOSE_TAB_MODE_RIGHT,
} termi_action_close_tab_mode_e;

// apprt.surface.Message.ChildExited
typedef struct {
  uint32_t exit_code;
  uint64_t timetime_ms;
} termi_surface_message_childexited_s;

// terminal.osc.Command.ProgressReport.State
typedef enum {
  TERMI_PROGRESS_STATE_REMOVE,
  TERMI_PROGRESS_STATE_SET,
  TERMI_PROGRESS_STATE_ERROR,
  TERMI_PROGRESS_STATE_INDETERMINATE,
  TERMI_PROGRESS_STATE_PAUSE,
} termi_action_progress_report_state_e;

// terminal.osc.Command.ProgressReport.C
typedef struct {
  termi_action_progress_report_state_e state;
  // -1 if no progress was reported, otherwise 0-100 indicating percent
  // completeness.
  int8_t progress;
} termi_action_progress_report_s;

// apprt.action.CommandFinished.C
typedef struct {
  // -1 if no exit code was reported, otherwise 0-255
  int16_t exit_code;
  // number of nanoseconds that command was running for
  uint64_t duration;
} termi_action_command_finished_s;

// apprt.action.StartSearch.C
typedef struct {
  const char* needle;
} termi_action_start_search_s;

// apprt.action.SearchTotal
typedef struct {
  ssize_t total;
} termi_action_search_total_s;

// apprt.action.SearchSelected
typedef struct {
  ssize_t selected;
} termi_action_search_selected_s;

// terminal.Scrollbar
typedef struct {
  uint64_t total;
  uint64_t offset;
  uint64_t len;
} termi_action_scrollbar_s;

// apprt.Action.Key
typedef enum {
  TERMI_ACTION_QUIT,
  TERMI_ACTION_NEW_WINDOW,
  TERMI_ACTION_NEW_TAB,
  TERMI_ACTION_CLOSE_TAB,
  TERMI_ACTION_NEW_SPLIT,
  TERMI_ACTION_CLOSE_ALL_WINDOWS,
  TERMI_ACTION_TOGGLE_MAXIMIZE,
  TERMI_ACTION_TOGGLE_FULLSCREEN,
  TERMI_ACTION_TOGGLE_TAB_OVERVIEW,
  TERMI_ACTION_TOGGLE_WINDOW_DECORATIONS,
  TERMI_ACTION_TOGGLE_QUICK_TERMINAL,
  TERMI_ACTION_TOGGLE_COMMAND_PALETTE,
  TERMI_ACTION_TOGGLE_VISIBILITY,
  TERMI_ACTION_TOGGLE_BACKGROUND_OPACITY,
  TERMI_ACTION_MOVE_TAB,
  TERMI_ACTION_GOTO_TAB,
  TERMI_ACTION_GOTO_SPLIT,
  TERMI_ACTION_GOTO_WINDOW,
  TERMI_ACTION_RESIZE_SPLIT,
  TERMI_ACTION_EQUALIZE_SPLITS,
  TERMI_ACTION_TOGGLE_SPLIT_ZOOM,
  TERMI_ACTION_PRESENT_TERMINAL,
  TERMI_ACTION_SIZE_LIMIT,
  TERMI_ACTION_RESET_WINDOW_SIZE,
  TERMI_ACTION_INITIAL_SIZE,
  TERMI_ACTION_CELL_SIZE,
  TERMI_ACTION_SCROLLBAR,
  TERMI_ACTION_RENDER,
  TERMI_ACTION_INSPECTOR,
  TERMI_ACTION_RENDER_INSPECTOR,
  TERMI_ACTION_EXPORT_TERMINAL_IO,
  TERMI_ACTION_DESKTOP_NOTIFICATION,
  TERMI_ACTION_SET_TITLE,
  TERMI_ACTION_SET_TAB_TITLE,
  TERMI_ACTION_SET_WINDOW_TITLE,
  TERMI_ACTION_PROMPT_TITLE,
  TERMI_ACTION_PWD,
  TERMI_ACTION_MOUSE_SHAPE,
  TERMI_ACTION_MOUSE_VISIBILITY,
  TERMI_ACTION_MOUSE_OVER_LINK,
  TERMI_ACTION_RENDERER_HEALTH,
  TERMI_ACTION_OPEN_CONFIG,
  TERMI_ACTION_QUIT_TIMER,
  TERMI_ACTION_FLOAT_WINDOW,
  TERMI_ACTION_SECURE_INPUT,
  TERMI_ACTION_KEY_SEQUENCE,
  TERMI_ACTION_KEY_TABLE,
  TERMI_ACTION_COLOR_CHANGE,
  TERMI_ACTION_RELOAD_CONFIG,
  TERMI_ACTION_CONFIG_CHANGE,
  TERMI_ACTION_CLOSE_WINDOW,
  TERMI_ACTION_RING_BELL,
  TERMI_ACTION_SELECTION_CHANGED,
  TERMI_ACTION_UNDO,
  TERMI_ACTION_REDO,
  TERMI_ACTION_CHECK_FOR_UPDATES,
  TERMI_ACTION_OPEN_URL,
  TERMI_ACTION_SHOW_CHILD_EXITED,
  TERMI_ACTION_PROGRESS_REPORT,
  TERMI_ACTION_SHOW_ON_SCREEN_KEYBOARD,
  TERMI_ACTION_COMMAND_FINISHED,
  TERMI_ACTION_START_SEARCH,
  TERMI_ACTION_END_SEARCH,
  TERMI_ACTION_SEARCH_TOTAL,
  TERMI_ACTION_SEARCH_SELECTED,
  TERMI_ACTION_READONLY,
  TERMI_ACTION_COPY_TITLE_TO_CLIPBOARD,
  TERMI_ACTION_MOVE_TAB_TO_NEW_WINDOW,
  TERMI_ACTION_RESIZE_WINDOW,
  TERMI_ACTION_COMMAND_STARTED,
  TERMI_ACTION_COMMAND_HEADER,
} termi_action_tag_e;

typedef union {
  termi_action_split_direction_e new_split;
  termi_action_fullscreen_e toggle_fullscreen;
  termi_action_move_tab_s move_tab;
  termi_action_goto_tab_e goto_tab;
  termi_action_goto_split_e goto_split;
  termi_action_goto_window_e goto_window;
  termi_action_resize_split_s resize_split;
  termi_action_size_limit_s size_limit;
  termi_action_initial_size_s initial_size;
  termi_action_resize_window_s resize_window;
  termi_action_cell_size_s cell_size;
  termi_action_scrollbar_s scrollbar;
  termi_action_inspector_e inspector;
  termi_action_export_terminal_io_s export_terminal_io;
  termi_action_desktop_notification_s desktop_notification;
  termi_action_set_title_s set_title;
  termi_action_set_title_s set_tab_title;
  termi_action_prompt_title_e prompt_title;
  termi_action_pwd_s pwd;
  termi_action_mouse_shape_e mouse_shape;
  termi_action_mouse_visibility_e mouse_visibility;
  termi_action_mouse_over_link_s mouse_over_link;
  termi_action_renderer_health_e renderer_health;
  termi_action_quit_timer_e quit_timer;
  termi_action_float_window_e float_window;
  termi_action_secure_input_e secure_input;
  termi_action_key_sequence_s key_sequence;
  termi_action_key_table_s key_table;
  termi_action_color_change_s color_change;
  termi_action_reload_config_s reload_config;
  termi_action_config_change_s config_change;
  termi_action_open_url_s open_url;
  termi_action_close_tab_mode_e close_tab_mode;
  termi_surface_message_childexited_s child_exited;
  termi_action_progress_report_s progress_report;
  termi_action_command_finished_s command_finished;
  termi_action_start_search_s start_search;
  termi_action_search_total_s search_total;
  termi_action_search_selected_s search_selected;
  termi_action_readonly_e readonly;
  termi_action_open_config_e open_config;
  termi_action_command_header_s command_header;
} termi_action_u;

typedef struct {
  termi_action_tag_e tag;
  termi_action_u action;
} termi_action_s;

typedef void (*termi_runtime_wakeup_cb)(void*);
typedef termi_clipboard_read_result_e (*termi_runtime_read_clipboard_cb)(
    void*,
    termi_clipboard_e,
    void*,
    const char* const*,
    size_t,
    bool);
typedef void (*termi_runtime_confirm_read_clipboard_cb)(
    void*,
    const termi_clipboard_confirm_s*,
    void*,
    termi_clipboard_request_e);
typedef void (*termi_runtime_write_clipboard_cb)(void*,
                                                   termi_clipboard_e,
                                                   const termi_clipboard_content_s*,
                                                   size_t,
                                                   bool);
typedef void (*termi_runtime_close_surface_cb)(void*, bool);
typedef bool (*termi_runtime_action_cb)(termi_app_t,
                                          termi_target_s,
                                          termi_action_s);

typedef struct {
  void* userdata;
  bool supports_selection_clipboard;
  termi_runtime_wakeup_cb wakeup_cb;
  termi_runtime_action_cb action_cb;
  termi_runtime_read_clipboard_cb read_clipboard_cb;
  termi_runtime_confirm_read_clipboard_cb confirm_read_clipboard_cb;
  termi_runtime_write_clipboard_cb write_clipboard_cb;
  termi_runtime_close_surface_cb close_surface_cb;
} termi_runtime_config_s;

// apprt.ipc.Target.Key
typedef enum {
  TERMI_IPC_TARGET_CLASS,
  TERMI_IPC_TARGET_DETECT,
} termi_ipc_target_tag_e;

typedef union {
  char *klass;
} termi_ipc_target_u;

typedef struct {
  termi_ipc_target_tag_e tag;
  termi_ipc_target_u target;
} chostty_ipc_target_s;

// apprt.ipc.Action.NewWindow
typedef struct {
  // This should be a null terminated list of strings.
  const char **arguments;
} termi_ipc_action_new_window_s;

typedef union {
  termi_ipc_action_new_window_s new_window;
} termi_ipc_action_u;

// apprt.ipc.Action.Key
typedef enum {
  TERMI_IPC_ACTION_NEW_WINDOW,
  TERMI_IPC_ACTION_NEW_TAB,
  TERMI_IPC_ACTION_TOGGLE_QUICK_TERMINAL,
} termi_ipc_action_tag_e;

//-------------------------------------------------------------------
// Published API

TERMI_API int termi_init(uintptr_t, char**);
TERMI_API void termi_cli_try_action(void);
TERMI_API termi_info_s termi_info(void);
TERMI_API const char* termi_translate(const char*);
TERMI_API void termi_string_free(termi_string_s);

TERMI_API termi_config_t termi_config_new();
TERMI_API void termi_config_free(termi_config_t);
TERMI_API termi_config_t termi_config_clone(termi_config_t);
TERMI_API void termi_config_load_cli_args(termi_config_t);
TERMI_API void termi_config_load_file(termi_config_t, const char*);
TERMI_API void termi_config_load_default_files(termi_config_t);
TERMI_API void termi_config_load_recursive_files(termi_config_t);
TERMI_API void termi_config_finalize(termi_config_t);
TERMI_API bool termi_config_get(termi_config_t, void*, const char*, uintptr_t);
TERMI_API termi_input_trigger_s termi_config_trigger(termi_config_t,
                                                              const char*,
                                                              uintptr_t);
TERMI_API bool termi_config_key_is_binding(termi_config_t, termi_input_key_s);
TERMI_API uint32_t termi_config_diagnostics_count(termi_config_t);
TERMI_API termi_diagnostic_s termi_config_get_diagnostic(termi_config_t, uint32_t);
TERMI_API termi_string_s termi_config_open_path(void);

TERMI_API termi_app_t termi_app_new(const termi_runtime_config_s*,
                                             termi_config_t);
TERMI_API void termi_app_free(termi_app_t);
TERMI_API void termi_app_tick(termi_app_t);
TERMI_API void* termi_app_userdata(termi_app_t);
TERMI_API void termi_app_set_focus(termi_app_t, bool);
TERMI_API bool termi_app_key(termi_app_t, termi_input_key_s);
TERMI_API void termi_app_keyboard_changed(termi_app_t);
TERMI_API void termi_app_open_config(termi_app_t);
TERMI_API void termi_app_update_config(termi_app_t, termi_config_t);
TERMI_API bool termi_app_needs_confirm_quit(termi_app_t);
TERMI_API bool termi_app_has_global_keybinds(termi_app_t);
TERMI_API void termi_app_set_color_scheme(termi_app_t, termi_color_scheme_e);

TERMI_API termi_surface_config_s termi_surface_config_new();

TERMI_API termi_surface_t termi_surface_new(termi_app_t,
                                                     const termi_surface_config_s*);
TERMI_API void termi_surface_free(termi_surface_t);
TERMI_API void* termi_surface_userdata(termi_surface_t);
TERMI_API termi_app_t termi_surface_app(termi_surface_t);
TERMI_API termi_surface_config_s termi_surface_inherited_config(termi_surface_t, termi_surface_context_e);
TERMI_API void termi_surface_update_config(termi_surface_t, termi_config_t);
TERMI_API bool termi_surface_needs_confirm_quit(termi_surface_t);
TERMI_API bool termi_surface_process_exited(termi_surface_t);
TERMI_API void termi_surface_refresh(termi_surface_t);
TERMI_API void termi_surface_draw(termi_surface_t);
TERMI_API void termi_surface_set_content_scale(termi_surface_t, double, double);
TERMI_API void termi_surface_set_focus(termi_surface_t, bool);
TERMI_API void termi_surface_set_occlusion(termi_surface_t, bool);
TERMI_API void termi_surface_set_size(termi_surface_t, uint32_t, uint32_t);
TERMI_API termi_surface_size_s termi_surface_size(termi_surface_t);
TERMI_API uint64_t termi_surface_foreground_pid(termi_surface_t);
TERMI_API termi_string_s termi_surface_tty_name(termi_surface_t);
TERMI_API void termi_surface_set_color_scheme(termi_surface_t,
                                                     termi_color_scheme_e);
TERMI_API termi_input_mods_e termi_surface_key_translation_mods(termi_surface_t,
                                                                         termi_input_mods_e);
TERMI_API bool termi_surface_key(termi_surface_t, termi_input_key_s);
TERMI_API bool termi_surface_key_is_binding(termi_surface_t,
                                                   termi_input_key_s,
                                                   termi_binding_flags_e*);
TERMI_API void termi_surface_text(termi_surface_t, const char*, uintptr_t);
TERMI_API void termi_surface_paste_text(termi_surface_t, const char*, uintptr_t);
TERMI_API void termi_surface_preedit(termi_surface_t, const char*, uintptr_t);
TERMI_API bool termi_surface_mouse_captured(termi_surface_t);
TERMI_API bool termi_surface_mouse_button(termi_surface_t,
                                                 termi_input_mouse_state_e,
                                                 termi_input_mouse_button_e,
                                                 termi_input_mods_e);
TERMI_API void termi_surface_mouse_pos(termi_surface_t,
                                              double,
                                              double,
                                              termi_input_mods_e);
TERMI_API void termi_surface_mouse_scroll(termi_surface_t,
                                                 double,
                                                 double,
                                                 termi_input_scroll_mods_t);
TERMI_API void termi_surface_mouse_pressure(termi_surface_t, uint32_t, double);
TERMI_API void termi_surface_ime_point(termi_surface_t, double*, double*, double*, double*);
TERMI_API void termi_surface_request_close(termi_surface_t);
TERMI_API void termi_surface_split(termi_surface_t, termi_action_split_direction_e);
TERMI_API void termi_surface_split_focus(termi_surface_t,
                                                termi_action_goto_split_e);
TERMI_API void termi_surface_split_resize(termi_surface_t,
                                                 termi_action_resize_split_direction_e,
                                                 uint16_t);
TERMI_API void termi_surface_split_equalize(termi_surface_t);
TERMI_API bool termi_surface_binding_action(termi_surface_t, const char*, uintptr_t);
TERMI_API void termi_surface_complete_clipboard_request(
    termi_surface_t,
    const termi_clipboard_complete_s*,
    void*);
TERMI_API void termi_surface_deny_clipboard_request(termi_surface_t,
                                                           void*);
TERMI_API bool termi_surface_has_selection(termi_surface_t);
TERMI_API bool termi_surface_read_selection(termi_surface_t, termi_text_s*);
TERMI_API bool termi_surface_read_text(termi_surface_t,
                                              termi_selection_s,
                                              termi_text_s*);
TERMI_API void termi_surface_free_text(termi_surface_t, termi_text_s*);

#ifdef __APPLE__
TERMI_API void termi_surface_set_display_id(termi_surface_t, uint32_t);
TERMI_API void* termi_surface_quicklook_font(termi_surface_t);
TERMI_API bool termi_surface_quicklook_word(termi_surface_t, termi_text_s*);
#endif

TERMI_API termi_inspector_t termi_surface_inspector(termi_surface_t);
TERMI_API void termi_inspector_free(termi_surface_t);
TERMI_API void termi_inspector_set_focus(termi_inspector_t, bool);
TERMI_API void termi_inspector_set_content_scale(termi_inspector_t, double, double);
TERMI_API void termi_inspector_set_size(termi_inspector_t, uint32_t, uint32_t);
TERMI_API void termi_inspector_mouse_button(termi_inspector_t,
                                                   termi_input_mouse_state_e,
                                                   termi_input_mouse_button_e,
                                                   termi_input_mods_e);
TERMI_API void termi_inspector_mouse_pos(termi_inspector_t, double, double);
TERMI_API void termi_inspector_mouse_scroll(termi_inspector_t,
                                                   double,
                                                   double,
                                                   termi_input_scroll_mods_t);
TERMI_API void termi_inspector_key(termi_inspector_t,
                                          termi_input_action_e,
                                          termi_input_key_e,
                                          termi_input_mods_e);
TERMI_API void termi_inspector_text(termi_inspector_t, const char*);

#ifdef __APPLE__
TERMI_API bool termi_inspector_metal_init(termi_inspector_t, void*);
TERMI_API void termi_inspector_metal_render(termi_inspector_t, void*, void*);
TERMI_API bool termi_inspector_metal_shutdown(termi_inspector_t);
#endif

// APIs I'd like to get rid of eventually but are still needed for now.
// Don't use these unless you know what you're doing.
TERMI_API void termi_set_window_background_blur(termi_app_t, void*);

// Benchmark API, if available.
TERMI_API bool termi_benchmark_cli(const char*, const char*);

#ifdef __cplusplus
}
#endif

#endif /* TERMI_H */

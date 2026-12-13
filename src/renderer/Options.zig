//! The options that are used to configure a renderer.

const objc = @import("objc");
const surface_message = @import("../surface_message/main.zig");
const font = @import("../font/main.zig");
const renderer = @import("../renderer.zig");

/// The device state that corresponds to the physical GPU
/// we'd like to render to.
device: *renderer.Device,

/// The derived configuration for this renderer implementation.
config: renderer.Renderer.DerivedConfig,

/// The font grid that should be used along with the key for deref-ing.
font_grid: *font.SharedGrid,

/// The size of everything.
size: renderer.Size,

/// The mailbox for sending the surface messages. This is only valid
/// once the thread has started and should not be used outside of the thread.
surface_mailbox: surface_message.Mailbox,

/// The NSView to render into and its content scale.
nsview: objc.Object,
content_scale: f32,

/// The renderer thread.
thread: *renderer.Thread,

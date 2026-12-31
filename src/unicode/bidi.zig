//! Codepoint properties that right-to-left text needs.
const uucode = @import("uucode");

pub const Class = uucode.types.BidiClass;
pub const JoiningType = uucode.types.JoiningType;

/// The Bidi_Class property (UAX #9, table 4).
pub fn class(cp: u21) Class {
    if (cp > uucode.config.max_code_point) return .other_neutrals;
    return uucode.get(.bidi_class, cp);
}

/// How a letter connects to its neighbors in a joined script such as Arabic.
pub fn joiningType(cp: u21) JoiningType {
    if (cp > uucode.config.max_code_point) return .non_joining;
    return uucode.get(.joining_type, cp);
}

test "bidi class" {
    const testing = @import("std").testing;
    try testing.expectEqual(Class.left_to_right, class('a'));
    try testing.expectEqual(Class.european_number, class('1'));
    try testing.expectEqual(Class.right_to_left, class(0x05D0)); // Hebrew alef
    try testing.expectEqual(Class.right_to_left_arabic, class(0x0645)); // Arabic meem
    try testing.expectEqual(Class.arabic_number, class(0x0661)); // Arabic-Indic one
}

test "joining type" {
    const testing = @import("std").testing;
    try testing.expectEqual(JoiningType.dual_joining, joiningType(0x0645)); // meem
    try testing.expectEqual(JoiningType.right_joining, joiningType(0x0627)); // alef
    try testing.expectEqual(JoiningType.non_joining, joiningType('a'));
}

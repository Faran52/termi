const HwyTargets = @import("../targets.zig").Targets;

pub fn detect(t: *HwyTargets) i64 {
    // All Apple Silicon has AES.
    t.neon = true;

    // NEON_BF16 needs FP16 conversions, DotProd, BF16 and I8MM, matching
    // upstream Highway 1.4 hwy/targets.cc. BF16 and I8MM arrived with
    // M2 / A15 (2022). Some macOS versions report HPFPCvt under a
    // different key, so check both.
    const has_hpfpcvt = darwinSysctlBool("hw.optional.AdvSIMD_HPFPCvt") or
        darwinSysctlBool("hw.optional.arm.AdvSIMD_HPFPCvt");
    if (has_hpfpcvt and
        darwinSysctlBool("hw.optional.arm.FEAT_DotProd") and
        darwinSysctlBool("hw.optional.arm.FEAT_BF16") and
        darwinSysctlBool("hw.optional.arm.FEAT_I8MM"))
    {
        t.neon_bf16 = true;
    }

    // Apple Silicon does not support SVE.
    return @bitCast(t.*);
}

fn darwinSysctlBool(comptime name: [:0]const u8) bool {
    var value: c_int = 0;
    var len: usize = @sizeOf(c_int);
    const rc = sysctlbyname(name.ptr, &value, &len, null, 0);
    return rc == 0 and value != 0;
}

// We can rely on libc for macOS because libsystem is always available.
extern "c" fn sysctlbyname(
    name: [*:0]const u8,
    oldp: ?*anyopaque,
    oldlenp: ?*usize,
    newp: ?*const anyopaque,
    newlen: usize,
) c_int;

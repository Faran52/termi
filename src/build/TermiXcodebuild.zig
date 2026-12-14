const Termi = @This();

const std = @import("std");
const builtin = @import("builtin");
const RunStep = std.Build.Step.Run;
const Config = @import("Config.zig");
const Docs = @import("TermiDocs.zig");
const I18n = @import("TermiI18n.zig");
const Resources = @import("TermiResources.zig");
const XCFramework = @import("TermiXCFramework.zig");

build: *std.Build.Step.Run,
open: *std.Build.Step.Run,
copy: *std.Build.Step.Run,
xctest: *std.Build.Step.Run,

pub const Deps = struct {
    xcframework: *const XCFramework,
    docs: *const Docs,
    i18n: ?*const I18n,
    resources: *const Resources,
};

pub fn init(
    b: *std.Build,
    config: *const Config,
    deps: Deps,
) !Termi {
    const xc_config = switch (config.optimize) {
        .debug => "Debug",
        .safe,
        .small,
        .fast,
        => "ReleaseLocal",
    };

    // Apple Silicon only.
    const xc_arch: ?[]const u8 = switch (deps.xcframework.target) {
        .native => "arm64",
    };

    const env = b.graph.environ_map;
    const app_path = b.fmt("macos/build/{s}/Termi.app", .{xc_config});

    // Our step to build the Termi macOS app.
    const build = build: {
        // External environment variables can mess up xcodebuild, so
        // we create a new empty environment. HOME stays: Swift package
        // resolution needs it on a machine with no packages checked out yet.
        const env_map = try b.allocator.create(std.process.Environ.Map);
        env_map.* = .init(b.allocator);
        if (env.get("PATH")) |v| try env_map.put("PATH", v);
        if (env.get("HOME")) |v| try env_map.put("HOME", v);

        const step = RunStep.create(b, "xcodebuild");
        step.has_side_effects = true;
        step.cwd = b.path("macos");
        step.environ_map = env_map;
        step.addArgs(&.{
            "xcodebuild",
            // A scheme build (not -target) so Swift packages with C targets,
            // like swift-markdown's cmark, get their header search paths.
            // SYMROOT (absolute, or packages resolve it per project) keeps the
            // output in macos/build/<config>.
            "-scheme",
            "Termi",
            "-configuration",
            xc_config,
        });
        step.addPrefixedDirectoryArg("SYMROOT=", b.path("macos/build"));

        // The bundle version comes from the build, not the Xcode project.
        step.addArg(b.fmt("MARKETING_VERSION={d}.{d}.{d}", .{
            config.version.major,
            config.version.minor,
            config.version.patch,
        }));
        if (config.build_number) |n| step.addArg(b.fmt("CURRENT_PROJECT_VERSION={d}", .{n}));

        // If we have a specific architecture, we need to pass it
        // to xcodebuild.
        if (xc_arch) |arch| step.addArgs(&.{ "-arch", arch });

        // We need the xcframework
        deps.xcframework.addStepDependencies(&step.step);

        // We also need all these resources because the xcode project
        // references them via symlinks.
        deps.resources.addStepDependencies(&step.step);
        if (deps.i18n) |v| v.addStepDependencies(&step.step);
        deps.docs.installDummy(&step.step);

        // Expect success
        step.expectExitCode(0);

        break :build step;
    };

    const xctest = xctest: {
        const env_map = try b.allocator.create(std.process.Environ.Map);
        env_map.* = .init(b.allocator);
        if (env.get("PATH")) |v| try env_map.put("PATH", v);

        const step = RunStep.create(b, "xcodebuild test");
        step.has_side_effects = true;
        step.cwd = b.path("macos");
        step.environ_map = env_map;
        step.addArgs(&.{
            "xcodebuild",
            "test",
            "-scheme",
            "Termi",
            "-skip-testing",
            "TermiUITests",
        });
        if (xc_arch) |arch| step.addArgs(&.{ "-arch", arch });

        // We need the xcframework
        deps.xcframework.addStepDependencies(&step.step);

        // We also need all these resources because the xcode project
        // references them via symlinks.
        deps.resources.addStepDependencies(&step.step);
        if (deps.i18n) |v| v.addStepDependencies(&step.step);
        deps.docs.installDummy(&step.step);

        // Expect success
        step.expectExitCode(0);

        break :xctest step;
    };

    // Our step to open the resulting Termi app.
    const open = open: {
        const disable_save_state = RunStep.create(b, "disable save state");
        disable_save_state.has_side_effects = true;
        disable_save_state.addArgs(&.{
            "/usr/libexec/PlistBuddy",
            "-c",
            // We'll have to change this to `Set` if we ever put this
            // into our Info.plist.
            "Add :NSQuitAlwaysKeepsWindows bool false",
            b.fmt("{s}/Contents/Info.plist", .{app_path}),
        });
        disable_save_state.expectExitCode(0);
        disable_save_state.step.dependOn(&build.step);

        const open = RunStep.create(b, "run Termi app");
        open.has_side_effects = true;
        open.cwd = b.path("");
        open.addArgs(&.{b.fmt(
            "{s}/Contents/MacOS/termi",
            .{app_path},
        )});

        // Open depends on the app
        open.step.dependOn(&build.step);
        open.step.dependOn(&disable_save_state.step);

        // This overrides our default behavior and forces logs to show
        // up on stderr (in addition to the centralized macOS log).
        open.setEnvironmentVariable("TERMI_LOG", "stderr,macos");

        // Configure how we're launching
        open.setEnvironmentVariable("TERMI_MAC_LAUNCH_SOURCE", "zig_run");
        open.addPassthruArgs();

        break :open open;
    };

    // Our step to copy the app bundle to the install path.
    // We have to use `cp -R` because there are symlinks in the
    // bundle.
    const copy = copy: {
        // Remove the old bundle first: overwriting a signed binary in place
        // leaves macOS with a stale signature, and it kills the process.
        const step = RunStep.create(b, "copy app bundle");
        step.addArgs(&.{ "/bin/sh", "-c", "rm -rf \"$2/Termi.app\" && cp -R \"$1\" \"$2\"", "sh" });
        step.addFileArg(b.path(app_path));
        step.addDirectoryArg2(b.graph.path(.install_prefix, ""), .{});
        step.step.dependOn(&build.step);
        break :copy step;
    };

    return .{
        .build = build,
        .open = open,
        .copy = copy,
        .xctest = xctest,
    };
}

pub fn install(self: *const Termi) void {
    const b = self.copy.step.owner;
    b.getInstallStep().dependOn(&self.copy.step);
}

pub fn installXcframework(self: *const Termi) void {
    const b = self.build.step.owner;
    b.getInstallStep().dependOn(&self.build.step);
}

pub fn addTestStepDependencies(
    self: *const Termi,
    other_step: *std.Build.Step,
) void {
    other_step.dependOn(&self.xctest.step);
}

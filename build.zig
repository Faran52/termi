const std = @import("std");
const builtin = @import("builtin");
const buildpkg = @import("src/build/main.zig");
const translate_c = @import("translate_c");

/// App version from build.zig.zon.
const app_zon_version = @import("build.zig.zon").version;

/// Library version, kept separate from the app version.
const lib_version = "0.1.0-dev";

/// Minimum required zig version.
const minimum_zig_version = @import("build.zig.zon").minimum_zig_version;

comptime {
    buildpkg.requireZig(minimum_zig_version);
}

pub fn build(b: *std.Build) !void {
    // This defines all the available build options (e.g. `-D`). If you
    // want to know what options are available, you can run `--help` or
    // you can read `src/build/Config.zig`.

    // If we have a VERSION file then we use that as the version source of
    // truth. Otherwise we fall back to what is in the build.zig.zon.
    const file_version: ?[]const u8 = if (b.root.root_dir.handle.readFileAlloc(
        b.graph.io,
        "VERSION",
        b.allocator,
        .limited(128),
    )) |content| std.mem.trim(
        u8,
        content,
        &std.ascii.whitespace,
    ) else |_| null;

    const config = try buildpkg.Config.init(
        b,
        file_version orelse app_zon_version,
        lib_version,
    );
    const test_filters = b.option(
        [][]const u8,
        "test-filter",
        "Filter for test. Only applies to Zig tests.",
    ) orelse &[0][]const u8{};

    if (!config.target.result.os.tag.isDarwin()) {
        _ = b.addFail("this project builds only for macOS");
        return;
    }

    // Dependencies used by many artifacts.
    const deps = try buildpkg.SharedDeps.init(b, &config);

    const run_step = b.step("run", "Run the app");
    const test_step = b.step("test", "Run tests");
    const translations_step = b.step(
        "update-translations",
        "Update translation files",
    );

    // Architecture rules (src/build/lint) and zig fmt --check. Tests run it too.
    const lint_step = b.step("lint", "Check architecture rules and formatting");
    {
        const lint_exe = b.addExecutable(.{
            .name = "lint",
            .root_module = b.createModule(.{
                .root_source_file = b.path("src/build/lint/main.zig"),
                .target = b.graph.host,
            }),
        });
        const run = b.addRunArtifact(lint_exe);
        run.setCwd(b.path("."));
        run.addArgs(&.{ "src", "src/build/lint" });
        run.has_side_effects = true;
        lint_step.dependOn(&run.step);

        const fmt = b.addFmt(.{
            .paths = &.{ b.path("src"), b.path("pkg"), b.path("build.zig"), b.path("build.zig.zon") },
            .check = true,
        });
        lint_step.dependOn(&fmt.step);
        test_step.dependOn(lint_step);
    }

    // Resources like terminfo, shell integration, themes, etc.
    const resources = try buildpkg.TermiResources.init(b, &config, &deps);
    const i18n = if (config.i18n) try buildpkg.TermiI18n.init(b, &config) else null;

    // Docs. The Xcode project expects `share/man` to exist to copy into the
    // app bundle, so emit a placeholder when docs are off.
    const docs = try buildpkg.TermiDocs.init(b, &deps);
    if (config.emit_docs) {
        docs.install();
    } else {
        docs.installDummy(b.getInstallStep());
    }

    // Bench tools
    if (config.emit_bench) {
        const bench = try buildpkg.TermiBench.init(b, &deps);
        bench.install();
    }

    // Helpgen
    if (config.emit_helpgen) deps.help_strings.install();

    if (config.emit_xcframework or config.emit_macos_app) {
        const xcframework = try buildpkg.TermiXCFramework.init(
            b,
            &deps,
            config.xcframework_target,
        );
        if (config.emit_xcframework) {
            xcframework.install();

            // The xcframework build always installs resources because the
            // Xcode project contains references to them.
            resources.install();
            if (i18n) |v| v.install();
        }

        const macos_app = try buildpkg.TermiXcodebuild.init(
            b,
            &config,
            .{
                .xcframework = &xcframework,
                .docs = &docs,
                .i18n = if (i18n) |v| &v else null,
                .resources = &resources,
            },
        );
        if (config.emit_macos_app) {
            macos_app.install();
        }

        // "run" always forces a native-only build so it starts quickly.
        const xcframework_native = try buildpkg.TermiXCFramework.init(
            b,
            &deps,
            .native,
        );
        const macos_app_native_only = try buildpkg.TermiXcodebuild.init(
            b,
            &config,
            .{
                .xcframework = &xcframework_native,
                .docs = &docs,
                .i18n = if (i18n) |v| &v else null,
                .resources = &resources,
            },
        );
        run_step.dependOn(&macos_app_native_only.open.step);

        // If we have no test filters, run the app's tests too
        if (test_filters.len == 0) {
            macos_app_native_only.addTestStepDependencies(test_step);
        }
    }

    // Full unit tests
    {
        const test_exe = b.addTest(.{
            .name = "termi-test",
            .filters = test_filters,
            .root_module = b.createModule(.{
                .root_source_file = b.path("src/main.zig"),
                .target = config.baselineTarget(b.graph.io),
                .optimize = .debug,
                .strip = false,
                .omit_frame_pointer = false,
                .unwind_tables = .sync,
            }),
            .use_llvm = true,
        });
        if (config.emit_test_exe) {
            test_step.dependOn(&b.addInstallArtifact(test_exe, .{}).step);
        }
        _ = try deps.add(test_exe);

        addTermiH(b, test_exe.root_module, config.baselineTarget(b.graph.io), .debug);

        test_step.dependOn(&b.addRunArtifact(test_exe).step);
    }

    // update-translations updates the "pot" files, which are committed.
    if (i18n) |v| {
        translations_step.dependOn(v.update_step);
    } else {
        _ = b.addFail("cannot update translations when i18n is disabled");
    }
}

fn addTermiH(
    b: *std.Build,
    module: *std.Build.Module,
    target: std.Build.ResolvedTarget,
    optimize: std.lang.Optimize,
) void {
    translate_c.addImportToModule(b, "termi.h", module, .{
        .source = .{ .includes = .{ .files = &.{
            .{ .path = "termi.h" },
        } } },
        .target = target,
        .optimize = optimize,
        .system_include_paths = &.{b.path("include")},
    }) catch unreachable;
}

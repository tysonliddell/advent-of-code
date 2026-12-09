const std = @import("std");

const days = [_][]const u8{
    "day01", "day02", "day03", "day04", "day05", "day06",
    "day07", "day08", "day09",
};

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{
        .preferred_optimize_mode = .ReleaseFast,
    });

    const zbench = b.dependency("zbench", .{
        .target = target,
        .optimize = optimize,
    }).module("zbench");

    const test_all = b.step("test", "Run all tests");

    for (days) |day| {
        const mod = b.createModule(.{
            .root_source_file = b.path(b.fmt("src/{s}.zig", .{day})),
            .target = target,
            .optimize = optimize,
            .imports = &.{.{ .name = "zbench", .module = zbench }},
        });
        mod.addAnonymousImport(day, .{
            .root_source_file = b.path(b.fmt("./puzzle_input/{s}", .{day})),
        });

        // zig build dayXX -> build and run that day
        const exe = b.addExecutable(.{ .name = day, .root_module = mod });
        b.installArtifact(exe);
        const run = b.addRunArtifact(exe);
        b.step(day, b.fmt("Run {s}", .{day})).dependOn(&run.step);

        // zig build test-dayXX -> that day's tests + benchmarks
        const tests = b.addTest(.{ .name = day, .root_module = mod });
        const run_tests = b.addRunArtifact(tests);

        // zbench io redirection interferes with `zig build` io. Send stdio
        // straight to the terminal when running tests.
        run_tests.stdio = .inherit;

        b.step(b.fmt("test-{s}", .{day}), b.fmt("Test {s}", .{day})).dependOn(&run_tests.step);
        test_all.dependOn(&run_tests.step);
    }
}

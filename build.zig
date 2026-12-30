const std = @import("std");

pub fn build(b: *std.Build) void {
    const optimize = b.standardOptimizeOption(.{});
    const target = b.standardTargetOptions(.{});

    const nil = b.addExecutable(.{ .name = "nil", .version = .{ .major = 0, .minor = 1, .patch = 0 }, .root_module = b.createModule(.{ .optimize = optimize, .target = target, .root_source_file = b.path("src/main.zig") }) });

    b.installArtifact(nil);
}

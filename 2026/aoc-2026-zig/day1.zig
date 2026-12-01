const std = @import("std");

const alloc_buffer_size = 1024 * 1024;
var alloc_buf: [alloc_buffer_size]u8 = undefined;

fn parseInput(input: []const u8, allocator: std.mem.Allocator) !std.ArrayList(u64) {
    var iter = std.mem.tokenizeAny(u8, input, &std.ascii.whitespace);
    var values: std.ArrayList(u64) = .empty;

    while (iter.next()) |val| {
        try values.append(allocator, try std.fmt.parseInt(u64, val, 10));
    }

    return values;
}

pub fn main(init: std.process.Init) !void {
    var stdout_buffer: [1024]u8 = undefined;
    var stdout_writer = std.Io.File.stdout().writer(init.io, &stdout_buffer);
    var stdout = &stdout_writer.interface;

    var gpa = std.heap.FixedBufferAllocator.init(&alloc_buf);
    const allocator = gpa.allocator();

    const input = @embedFile("./puzzle_input/d01");
    var values = try parseInput(input, allocator);
    defer values.deinit(allocator);

    try stdout.print("{any}\n", .{values.items});
    try stdout.flush();
}

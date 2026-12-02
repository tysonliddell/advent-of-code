const std = @import("std");

const alloc_buffer_size = 1024 * 1024;
var alloc_buf: [alloc_buffer_size]u8 = undefined;

fn solvePart1(ids: []const u64, allocator: std.mem.Allocator) !u64 {
    var counter: std.AutoArrayHashMapUnmanaged(u64, usize) = .empty;
    defer counter.deinit(allocator);

    for (ids) |id| {
        const entry = try counter.getOrPutValue(allocator, id, 0);
        entry.value_ptr.* += 1;
    }

    const C = struct {
        values: []usize,
        pub fn lessThan(ctx: @This(), a_index: usize, b_index: usize) bool {
            return ctx.values[a_index] > ctx.values[b_index];   // reverse sort
        }
    };
    counter.sortUnstable(C{ .values = counter.values() });

    return counter.keys()[0] * counter.keys()[1] * counter.keys()[2];
}

pub fn main(init: std.process.Init) !void {
    var stdout_buffer: [1024]u8 = undefined;
    var stdout_writer = std.Io.File.stdout().writer(init.io, &stdout_buffer);
    var stdout = &stdout_writer.interface;

    var gpa = std.heap.FixedBufferAllocator.init(&alloc_buf);
    const allocator = gpa.allocator();

    const input = @embedFile("./puzzle_input/d01");
    var ids = try parseInput(input, allocator);
    defer ids.deinit(allocator);

    const part1_solution = try solvePart1(ids.items, allocator);

    try stdout.print("Part 1: {d}\n", .{part1_solution});
    try stdout.flush();
}

fn parseInput(input: []const u8, allocator: std.mem.Allocator) !std.ArrayList(u64) {
    var iter = std.mem.tokenizeAny(u8, input, &std.ascii.whitespace);
    var values: std.ArrayList(u64) = .empty;

    while (iter.next()) |val| {
        try values.append(allocator, try std.fmt.parseInt(u64, val, 10));
    }

    return values;
}

test "expect part 1 test input to give 186276" {
    const test_input = [_]u64{
        57, 57, 55, 57, 76, 78, 57, 45, 43, 78, 43, 76, 43, 78, 57, 45, 57,
        76, 43, 43, 76,
    };
    const expected_output = 186276;

    try std.testing.expectEqual(expected_output, try solvePart1(&test_input, std.testing.allocator));
}

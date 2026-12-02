const std = @import("std");

const alloc_buffer_size = 1024 * 1024;
var alloc_buf: [alloc_buffer_size]u8 = undefined;

const puzzle_input = @embedFile("day01");

fn solve(ids: []const u64, allocator: std.mem.Allocator) ![2]u64 {
    var counter: std.AutoArrayHashMapUnmanaged(u64, usize) = .empty;
    defer counter.deinit(allocator);

    for (ids) |id| {
        const entry = try counter.getOrPutValue(allocator, id, 0);
        entry.value_ptr.* += 1;
    }

    const C = struct {
        values: []usize,
        pub fn lessThan(ctx: @This(), a_index: usize, b_index: usize) bool {
            return ctx.values[a_index] < ctx.values[b_index];
        }
    };
    counter.sortUnstable(C{ .values = counter.values() });

    const sorted_keys = counter.keys();
    const part1_solution = prod(sorted_keys[sorted_keys.len - 3 ..]);
    const part2_solution = prod(sorted_keys[0..3]);
    return [_]u64{ part1_solution, part2_solution };
}

fn prod(vals: []u64) u64 {
    var result: u64 = 1;
    for (vals) |v| {
        result *= v;
    }
    return result;
}

pub fn main(init: std.process.Init) !void {
    var stdout_buffer: [1024]u8 = undefined;
    var stdout_writer = std.Io.File.stdout().writer(init.io, &stdout_buffer);
    var stdout = &stdout_writer.interface;

    var gpa = std.heap.FixedBufferAllocator.init(&alloc_buf);
    const allocator = gpa.allocator();

    var ids = try parseInput(puzzle_input, allocator);
    defer ids.deinit(allocator);

    const part1_solution, const part2_solution = try solve(ids.items, allocator);

    try stdout.print("Part 1: {d}\n", .{part1_solution});
    try stdout.print("Part 2: {d}\n", .{part2_solution});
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

const test_input = [_]u64{
    57, 57, 55, 57, 76, 78, 57, 45, 43, 78, 43, 76, 43, 78, 57, 45, 57,
    76, 43, 43, 76,
};

test "expect part 1 test input to give 186276" {
    const expected_output = 186276;

    const part1_solution = (try solve(&test_input, std.testing.allocator))[0];
    try std.testing.expectEqual(expected_output, part1_solution);
}

test "expect part 2 test input to give 193050" {
    const expected_output = 193050;

    const part2_solution = (try solve(&test_input, std.testing.allocator))[1];
    try std.testing.expectEqual(expected_output, part2_solution);
}

const BenchSolve = struct {
    mem: []u8,

    pub fn run(self: *BenchSolve, _: std.mem.Allocator) void {
        var fba: std.heap.FixedBufferAllocator = .init(self.mem); // fresh 1 MB each run
        const allocator = fba.allocator();

        var ids = parseInput(puzzle_input, allocator) catch @panic("parse failed!");
        defer ids.deinit(allocator);

        std.mem.doNotOptimizeAway(solve(ids.items, allocator) catch @panic("Solve error!"));
    }
};

test "bench" {
    const zbench = @import("zbench");
    const solve_mem = try std.testing.allocator.alloc(u8, alloc_buffer_size);
    defer std.testing.allocator.free(solve_mem);

    var bench = zbench.Benchmark.init(std.testing.allocator, .{});
    defer bench.deinit();

    try bench.addParam("solve part 1 and 2", &BenchSolve{ .mem = solve_mem }, .{});
    //try bench.run(std.testing.io, .stderr());
    try bench.run(std.testing.io, .stdout());
}

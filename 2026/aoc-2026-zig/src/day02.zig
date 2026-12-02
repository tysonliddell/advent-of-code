const std = @import("std");

const alloc_buffer_size = 1024 * 1024;
var alloc_buf: [alloc_buffer_size]u8 = undefined;

const puzzle_input = @embedFile("day02");

fn solve(instructions: []const u8, allocator: std.mem.Allocator) ![2]u64 {
    var part1_total: u64 = 0;
    var curr_colour: u8 = 'r';
    var counts = std.AutoHashMap(u8, u64).init(allocator);
    defer counts.deinit();

    for ("roygbv") |c| {
        try counts.put(c, 0);
    }
    for (instructions) |c| {
        part1_total += getDistance(curr_colour, c);
        counts.getEntry(c).?.value_ptr.* += 1;
        curr_colour = c;
    }

    var part2_total: u64 = 0;
    var dist_from_prev: u64 = 0;
    for ("rvbgyo") |c| {
        if (counts.get(c).? > 0) {
            part2_total += 6 * (counts.get(c).?);
            part2_total -= dist_from_prev;
            dist_from_prev = 0;
        }
        dist_from_prev += 1;
    }

    return [_]u64{ part1_total, part2_total };
}

fn getDistance(from: u8, to: u8) u64 {
    const a: u64 = switch (from) {
        'r' => 0,
        'o' => 1,
        'y' => 2,
        'g' => 3,
        'b' => 4,
        'v' => 5,
        else => @panic("Unexpected value"),
    };

    const b: u64 = switch (to) {
        'r' => 0,
        'o' => 1,
        'y' => 2,
        'g' => 3,
        'b' => 4,
        'v' => 5,
        else => @panic("Unexpected value"),
    };

    return if (b > a) b - a else 6 + b - a;
}

pub fn main(init: std.process.Init) !void {
    var stdout_buffer: [1024]u8 = undefined;
    var stdout_writer = std.Io.File.stdout().writer(init.io, &stdout_buffer);
    var stdout = &stdout_writer.interface;

    var gpa = std.heap.FixedBufferAllocator.init(&alloc_buf);
    const allocator = gpa.allocator();

    const instructions = try parseInput(puzzle_input);

    const part1_solution, const part2_solution = try solve(
        instructions,
        allocator,
    );

    try stdout.print("Part 1: {d}\n", .{part1_solution});
    try stdout.print("Part 2: {d}\n", .{part2_solution});
    try stdout.flush();
}

fn parseInput(input: []const u8) ![]const u8 {
    return std.mem.trim(u8, input, &std.ascii.whitespace);
}

test "expect part 1 test inputs" {
    try std.testing.expectEqual(11, (try solve("roygbv", std.testing.allocator))[0]);
    try std.testing.expectEqual(30, (try solve("vbgyor", std.testing.allocator))[0]);
    try std.testing.expectEqual(35, (try solve("vvvvvv", std.testing.allocator))[0]);
}

test "expect part 2 test inputs" {
    try std.testing.expectEqual(33, (try solve("vrvbvg", std.testing.allocator))[1]);
    try std.testing.expectEqual(55, (try solve("groovyyoyo", std.testing.allocator))[1]);
    try std.testing.expectEqual(103, (try solve("roygbvroygbvroygbv", std.testing.allocator))[1]);
}

const BenchSolve = struct {
    mem: []u8,

    pub fn run(self: *BenchSolve, _: std.mem.Allocator) void {
        var fba: std.heap.FixedBufferAllocator = .init(self.mem); // fresh 1 MB each run
        const allocator = fba.allocator();

        const instructions = parseInput(puzzle_input) catch @panic("parse failed!");

        std.mem.doNotOptimizeAway(solve(instructions, allocator) catch @panic("Solve error!"));
    }
};

test "bench" {
    const zbench = @import("zbench");
    const solve_mem = try std.testing.allocator.alloc(u8, alloc_buffer_size);
    defer std.testing.allocator.free(solve_mem);

    var bench = zbench.Benchmark.init(std.testing.allocator, .{});
    defer bench.deinit();

    try bench.addParam("solve part 1 and 2", &BenchSolve{ .mem = solve_mem }, .{});
    try bench.run(std.testing.io, .stdout());
}

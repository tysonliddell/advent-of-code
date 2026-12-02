const std = @import("std");

const puzzle_input = @embedFile("day02");

fn solve(instructions: []const u8) u64 {
    var total: u64 = 0;
    var curr_colour: u8 = 'r';
    for (instructions) |c| {
        total += getDistance(curr_colour, c);
        curr_colour = c;
    }

    return total;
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

    const instructions = try parseInput(puzzle_input);

    const part1_solution = solve(instructions);

    try stdout.print("Part 1: {d}\n", .{part1_solution});
    try stdout.flush();
}

fn parseInput(input: []const u8) ![]const u8 {
    return std.mem.trim(u8, input, &std.ascii.whitespace);
}

test "expect part 1 test inputs" {
    try std.testing.expectEqual(11, solve("roygbv"));
    try std.testing.expectEqual(30, solve("vbgyor"));
    try std.testing.expectEqual(35, solve("vvvvvv"));
}

// const BenchSolve = struct {
//     mem: []u8,

//     pub fn run(self: *BenchSolve, _: std.mem.Allocator) void {
//         var fba: std.heap.FixedBufferAllocator = .init(self.mem); // fresh 1 MB each run
//         const allocator = fba.allocator();

//         var ids = parseInput(puzzle_input, allocator) catch @panic("parse failed!");
//         defer ids.deinit(allocator);

//         std.mem.doNotOptimizeAway(solve(ids.items, allocator) catch @panic("Solve error!"));
//     }
// };

// test "bench" {
//     const zbench = @import("zbench");
//     const solve_mem = try std.testing.allocator.alloc(u8, alloc_buffer_size);
//     defer std.testing.allocator.free(solve_mem);

//     var bench = zbench.Benchmark.init(std.testing.allocator, .{});
//     defer bench.deinit();

//     try bench.addParam("solve part 1 and 2", &BenchSolve{ .mem = solve_mem }, .{});
//     try bench.run(std.testing.io, .stdout());
// }

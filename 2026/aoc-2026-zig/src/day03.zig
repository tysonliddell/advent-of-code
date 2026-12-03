const std = @import("std");

const alloc_buffer_size = 1024 * 1024;
var alloc_buf: [alloc_buffer_size]u8 = undefined;

const puzzle_input = @embedFile("day03");

const tree_char = '#';

const TreeSet = struct {
    positions: std.AutoArrayHashMapUnmanaged([2]i32, void),
    grid_size: i32,

    pub fn deinit(self: *@This(), a: std.mem.Allocator) void {
        self.positions.deinit(a);
    }
};

fn solve(trees: *const TreeSet) ![2]u64 {
    var square_count: u64 = 0;
    var rotated_square_count: u64 = 0;
    var iter = trees.positions.iterator();
    while (iter.next()) |top_left_vertex| {
        const row, const col = top_left_vertex.key_ptr.*;

        // find un-rotated squares
        const max_square_size: usize = @intCast(trees.grid_size - max(row, col) - 1);
        for (1..max_square_size + 1) |square_size| {
            if (trees.positions.contains([2]i32{ row, col + @as(i32, @intCast(square_size)) }) and
                trees.positions.contains([2]i32{ row + @as(i32, @intCast(square_size)), col }) and
                trees.positions.contains([2]i32{ row + @as(i32, @intCast(square_size)), col + @as(i32, @intCast(square_size)) }))
            {
                square_count += 1;
            }
        }

        // find rotated squares, search only a 90 degree arc to prevent counting duplicates
        var inner_iter = trees.positions.iterator();
        while (inner_iter.next()) |vertex_2| {
            const pos_row, const pos_col = vertex_2.key_ptr.*;
            if (pos_row > row and pos_col > col) {
                const dy = pos_row - row;
                const dx = pos_col - col;
                const vertex_3 = [2]i32{ pos_row + dx, pos_col - dy };
                const vertex_4 = [2]i32{ vertex_3[0] - dy, vertex_3[1] - dx };
                if (trees.positions.contains(vertex_3) and trees.positions.contains(vertex_4)) {
                    rotated_square_count += 1;
                }
            }
        }
    }

    return [_]u64{ square_count, square_count + rotated_square_count };
}

fn max(a: i32, b: i32) i32 {
    return if (a > b) a else b;
}

fn min(a: i32, b: i32) i32 {
    return if (a < b) a else b;
}

pub fn main(init: std.process.Init) !void {
    var stdout_buffer: [1024]u8 = undefined;
    var stdout_writer = std.Io.File.stdout().writer(init.io, &stdout_buffer);
    var stdout = &stdout_writer.interface;

    var gpa = std.heap.FixedBufferAllocator.init(&alloc_buf);
    const allocator = gpa.allocator();

    var trees = try parseInput(puzzle_input, allocator);
    defer trees.deinit(allocator);

    const part1_solution, const part2_solution = try solve(&trees);

    try stdout.print("Part 1: {d}\n", .{part1_solution});
    try stdout.print("Part 2: {d}\n", .{part2_solution});
    try stdout.flush();
}

fn parseInput(input: []const u8, allocator: std.mem.Allocator) !TreeSet {
    const trimmed = std.mem.trim(u8, input, "\n");
    var lines = std.mem.tokenizeScalar(u8, trimmed, '\n');

    var trees: TreeSet = .{
        .positions = .empty,
        .grid_size = 0,
    };
    while (lines.next()) |line| {
        trees.grid_size += 1;
        const row = trees.grid_size - 1;
        for (line, 0..) |c, col| {
            if (c == tree_char) {
                try trees.positions.put(allocator, [2]i32{ row, @intCast(col) }, {});
            }
        }
    }

    return trees;
}

test "part 1 test inputs" {
    const test_cases = [_]struct {
        input: []const u8,
        expected: u64,
    }{
        .{ .input = "#...#\n.....\n.....\n.....\n#...#\n", .expected = 1 },
        .{ .input = ".#..#\n.....\n.....\n.#..#\n.....\n", .expected = 1 },
        .{ .input = ".....\n.##..\n.##..\n.....\n.....\n", .expected = 1 },
        .{ .input = "#.###\n.##.#\n##.##\n.#.#.\n.##.#\n", .expected = 1 },
        .{ .input = "#..#\n.##.\n.##.\n#..#\n", .expected = 2 },
        .{ .input = "#...#\n.....\n..#.#\n.....\n#.#.#\n", .expected = 2 },
        .{ .input = "#...#..\n.......\n..#...#\n.......\n#...#..\n.......\n..#...#\n", .expected = 2 },
        .{ .input = ".##..\n.##.#\n.....\n#.##.\n..##.\n", .expected = 2 },
        .{ .input = "#.#.#\n.....\n#.#.#\n.....\n#.#.#\n", .expected = 5 },
        .{ .input = "#####\n#####\n#####\n#####\n#####\n", .expected = 30 },
    };

    for (test_cases) |tc| {
        var trees = try parseInput(tc.input, std.testing.allocator);
        defer trees.deinit(std.testing.allocator);

        const got = (try solve(&trees))[0];
        try std.testing.expectEqual(tc.expected, got);
    }
}

test "part 2 test inputs" {
    const test_cases = [_]struct {
        input: []const u8,
        expected: u64,
    }{
        .{ .input = "#...#\n.....\n.....\n.....\n#...#\n", .expected = 1 },
        .{ .input = ".#...\n....#\n.....\n#....\n...#.\n", .expected = 1 },
        .{ .input = "..#..\n.....\n#...#\n.....\n..#..\n", .expected = 1 },
        .{ .input = "....#..\n.......\n#......\n.......\n......#\n.......\n..#....\n", .expected = 1 },
        .{ .input = "#..#..#\n.......\n.......\n#..#..#\n.......\n.......\n#..#..#\n", .expected = 6 },
        .{ .input = "..#....\n....#..\n.#....#\n...#...\n#....#.\n..#....\n....#..\n", .expected = 6 },
        .{ .input = "#.###\n.##.#\n##.##\n.#.#.\n.##.#\n", .expected = 5 },
        .{ .input = "#######\n#######\n#######\n#######\n#######\n#######\n#######\n", .expected = 196 },
    };

    for (test_cases) |tc| {
        var trees = try parseInput(tc.input, std.testing.allocator);
        defer trees.deinit(std.testing.allocator);

        const got = (try solve(&trees))[1];
        try std.testing.expectEqual(tc.expected, got);
    }
}

const BenchSolve = struct {
    mem: []u8,

    pub fn run(self: *BenchSolve, _: std.mem.Allocator) void {
        var fba: std.heap.FixedBufferAllocator = .init(self.mem); // fresh 1 MB each run
        const allocator = fba.allocator();

        var trees = parseInput(puzzle_input, allocator) catch @panic("parse failed!");
        defer trees.deinit(allocator);

        std.mem.doNotOptimizeAway(solve(&trees) catch @panic("Solve error!"));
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

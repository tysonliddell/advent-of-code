const std = @import("std");

const alloc_buffer_size = 1024 * 1024;
var alloc_buf: [alloc_buffer_size]u8 = undefined;

const puzzle_input = @embedFile("day04");

const LineIterator = std.mem.TokenIterator(u8, .scalar);

const max_solution_length = 10;
const colours = "roygbv";
const q_buf_size = 1024 * 10;

fn solve(lines: *LineIterator, fba: *std.heap.FixedBufferAllocator) ![2]u64 {
    var part1_solution: u64 = 0;
    const part2_solution: u64 = 0;

    while (lines.next()) |line| {
        part1_solution += try solveLine(line, fba.allocator());
        fba.reset();
    }

    return [_]u64{ part1_solution, part2_solution };
}

fn solveLine(line: []const u8, allocator: std.mem.Allocator) !u64 {
    var q = try std.Deque([]const u8).initCapacity(allocator, q_buf_size);
    defer q.deinit(allocator);

    q.pushBackAssumeCapacity(&.{});
    while (true) {
        const curr_solution = q.popFront().?;
        defer allocator.free(curr_solution);
        if (isSolution(curr_solution, line)) {
            // drain the rest of the queue and clean up memory before returning
            while (q.len > 0) {
                allocator.free(q.popFront().?);
            }
            return curr_solution.len;
        }

        const next_colour = line[curr_solution.len];
        if (next_colour == '?') {
            for (colours) |c| {
                // low-level memory allocation, why not?
                var next: []u8 = try allocator.alloc(u8, curr_solution.len + 1);
                @memcpy(next[0..curr_solution.len], curr_solution);
                next[next.len - 1] = c;
                q.pushBackAssumeCapacity(next);
            }
        } else {
            var next: []u8 = try allocator.alloc(u8, curr_solution.len + 1);
            @memcpy(next[0..curr_solution.len], curr_solution);
            next[next.len - 1] = next_colour;
            q.pushBackAssumeCapacity(next);
        }
    }
    @panic("Did not find solution!");
}

fn isSolution(solution: []const u8, target: []const u8) bool {
    if (solution.len == 0) {
        return false;
    }

    for (target, 0..) |c, i| {
        if (c != '?' and c != solution[i % solution.len]) {
            return false;
        }
    }

    return true;
}

pub fn main(init: std.process.Init) !void {
    var stdout_buffer: [1024]u8 = undefined;
    var stdout_writer = std.Io.File.stdout().writer(init.io, &stdout_buffer);
    var stdout = &stdout_writer.interface;

    var fba = std.heap.FixedBufferAllocator.init(&alloc_buf);

    var lines = try parseInput(puzzle_input);
    const part1_solution, const part2_solution = try solve(&lines, &fba);

    try stdout.print("Part 1: {d}\n", .{part1_solution});
    try stdout.print("Part 2: {d}\n", .{part2_solution});
    try stdout.flush();
}

fn parseInput(input: []const u8) !LineIterator {
    const trimmed = std.mem.trim(u8, input, "\n");
    const lines = std.mem.tokenizeScalar(u8, trimmed, '\n');

    return lines;
}

test "part 1 test inputs" {
    const test_cases = [_]struct {
        input: []const u8,
        expected: u64,
    }{
        .{ .input = "rgbrgbrgbr", .expected = 3 },
        .{ .input = "?rv", .expected = 2 },
        .{ .input = "o??v???y", .expected = 5 },
        .{ .input = "??bg?v??", .expected = 4 },
        .{ .input = "??b?????", .expected = 1 },
        .{ .input = "???", .expected = 1 },
        .{ .input = "rgbrgbrgbr\n?rv\no??v???y\n??bg?v??\n??b?????\n???\n", .expected = 16 },
    };

    for (test_cases) |tc| {
        var lines = try parseInput(tc.input);
        var fba = std.heap.FixedBufferAllocator.init(&alloc_buf);
        const got = (try solve(&lines, &fba))[0];

        try std.testing.expectEqual(tc.expected, got);
        try std.testing.expectEqual(0, fba.end_index);
    }
}

const BenchSolve = struct {
    mem: []u8,

    pub fn run(self: *BenchSolve, _: std.mem.Allocator) void {
        var lines = try parseInput(puzzle_input);
        var fba = std.heap.FixedBufferAllocator.init(self.mem);
        std.mem.doNotOptimizeAway(solve(&lines, &fba) catch @panic("Solve error!"));
    }
};

test "bench" {
    const zbench = @import("zbench");
    var bench = zbench.Benchmark.init(std.testing.allocator, .{});
    defer bench.deinit();

    try bench.addParam("solve part 1 and 2", &BenchSolve{ .mem = &alloc_buf }, .{});
    try bench.run(std.testing.io, .stdout());
}

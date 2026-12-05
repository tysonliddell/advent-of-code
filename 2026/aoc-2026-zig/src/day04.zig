const std = @import("std");

const alloc_buffer_size = 1024 * 1024;
var alloc_buf: [alloc_buffer_size]u8 = undefined;

const puzzle_input = @embedFile("day04");

const LineIterator = std.mem.TokenIterator(u8, .scalar);

fn solve(lines: *LineIterator, gpa: std.mem.Allocator) ![2]usize {
    var lines_list: std.ArrayList([]const u8) = .empty;
    defer lines_list.deinit(gpa);

    var part1_solution: usize = 0;
    while (lines.next()) |line| {
        part1_solution += solveLine(line);
        try lines_list.append(gpa, line);
    }

    const joined_lines = try std.mem.concat(gpa, u8, lines_list.items);
    defer gpa.free(joined_lines);

    const part2_solution = solveLine(joined_lines);

    return [_]u64{ part1_solution, part2_solution };
}

fn solveLine(line: []const u8) usize {
    var seen: [10000]u8 = undefined;

    outer: for (1..line.len + 1) |cycle_len| {
        @memset(&seen, 0);
        for (line, 0..line.len) |c, i| {
            if (c == '?') {
                continue;
            }

            const offset = i % cycle_len;
            if (seen[offset] == 0) {
                seen[offset] = c;
            } else if (c != seen[offset]) {
                // invalid - bail!
                continue :outer;
            }
        }
        return cycle_len;
    }
    unreachable;
}

pub fn main(init: std.process.Init) !void {
    var stdout_buffer: [1024]u8 = undefined;
    var stdout_writer = std.Io.File.stdout().writer(init.io, &stdout_buffer);
    var stdout = &stdout_writer.interface;

    var fba = std.heap.FixedBufferAllocator.init(&alloc_buf);

    var lines = try parseInput(puzzle_input);
    const part1_solution, const part2_solution = try solve(&lines, fba.allocator());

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
        expected: usize,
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
        const got = (try solve(&lines, std.testing.allocator))[0];

        try std.testing.expectEqual(tc.expected, got);
    }
}

test "part 2 test inputs" {
    var lines = try parseInput("rro??\n?g\n?g???\n??r?????\n??g?\n??\nyy?v?o\n???v\nb?g??\n?y??v?or\n????r?o\n??\n?????\n?r??v?r\n");
    const got = (try solve(&lines, std.testing.allocator))[1];

    try std.testing.expectEqual(16, got);
}

fn benchSolve(_: std.mem.Allocator) void {
    var fba = std.heap.FixedBufferAllocator.init(&alloc_buf);
    var lines = try parseInput(puzzle_input);
    std.mem.doNotOptimizeAway(solve(&lines, fba.allocator()) catch @panic("error solving"));
}

test "bench" {
    const zbench = @import("zbench");
    var bench = zbench.Benchmark.init(std.testing.allocator, .{});
    defer bench.deinit();

    try bench.add("solve part 1 and 2", benchSolve, .{});
    try bench.run(std.testing.io, .stdout());
}

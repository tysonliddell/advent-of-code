const std = @import("std");

const alloc_buffer_size = 1024 * 1024;
var alloc_buf: [alloc_buffer_size]u8 = undefined;
const puzzle_input = @embedFile("day09");

const Trace = enum {
    vert,
    horiz,
    c_F,
    c_7,
    c_L,
    c_J,

    fn symbol(self: @This()) u8 {
        return switch (self) {
            .vert => '|',
            .horiz => '-',
            .c_F => 'F',
            .c_7 => '7',
            .c_L => 'L',
            .c_J => 'J',
        };
    }
};

fn Mainboard(size: usize) type {
    return [size][size]u8;
}

fn solve(comptime size: usize, board: *Mainboard(size)) [2]usize {
    while (fixTraces(size, board, 0)) {}
    const part1_solution = printTime(size, board);
    const part2_solution = 0;

    return .{ part1_solution, part2_solution };
}

fn fixTraces(comptime size: usize, board: *Mainboard(size), curr_tile_num: usize) bool {
    if (curr_tile_num == size * size) {
        return false;
    }
    var changes_made = false;

    if (board[curr_tile_num / size][curr_tile_num % size] == '.') {
        const possible_traces = getPossibleTraces(size, board, curr_tile_num);
        if (possible_traces.count() == 1) {
            var it = possible_traces.iterator();
            const trace = it.next().?;
            board[curr_tile_num / size][curr_tile_num % size] = trace.symbol();
            changes_made = true;
        }
    }

    return fixTraces(size, board, curr_tile_num + 1) or changes_made;
}

fn getPossibleTraces(comptime size: usize, board: *const Mainboard(size), curr_tile_num: usize) std.EnumSet(Trace) {
    const row = curr_tile_num / size;
    const col = curr_tile_num % size;

    var candidates: std.EnumSet(Trace) = .full;

    const cannot_connect_above = row == 0 or std.mem.findScalar(u8, "#-JL", board[row - 1][col]) != null;
    const cannot_connect_left = col == 0 or std.mem.findScalar(u8, "#|J7", board[row][col - 1]) != null;
    const cannot_connect_right = col == size - 1 or std.mem.findScalar(u8, "#|LF", board[row][col + 1]) != null;
    const cannot_connect_below = row == size - 1 or std.mem.findScalar(u8, "#-F7", board[row + 1][col]) != null;
    const must_connect_above = row > 0 and std.mem.findScalar(u8, "|F7", board[row - 1][col]) != null;
    const must_connect_left = col > 0 and std.mem.findScalar(u8, "-LF", board[row][col - 1]) != null;
    const must_connect_right = col < size - 1 and std.mem.findScalar(u8, "-7J", board[row][col + 1]) != null;
    const must_connect_below = row < size - 1 and std.mem.findScalar(u8, "|JL", board[row + 1][col]) != null;

    if (cannot_connect_above) candidates = candidates.intersectWith(std.EnumSet(Trace).initMany(&[_]Trace{ .horiz, .c_7, .c_F }));
    if (cannot_connect_left) candidates = candidates.intersectWith(std.EnumSet(Trace).initMany(&[_]Trace{ .vert, .c_F, .c_L }));
    if (cannot_connect_right) candidates = candidates.intersectWith(std.EnumSet(Trace).initMany(&[_]Trace{ .vert, .c_7, .c_J }));
    if (cannot_connect_below) candidates = candidates.intersectWith(std.EnumSet(Trace).initMany(&[_]Trace{ .horiz, .c_J, .c_L }));

    if (must_connect_above) candidates = candidates.intersectWith(std.EnumSet(Trace).initMany(&[_]Trace{ .vert, .c_J, .c_L }));
    if (must_connect_below) candidates = candidates.intersectWith(std.EnumSet(Trace).initMany(&[_]Trace{ .vert, .c_7, .c_F }));
    if (must_connect_left) candidates = candidates.intersectWith(std.EnumSet(Trace).initMany(&[_]Trace{ .horiz, .c_7, .c_J }));
    if (must_connect_right) candidates = candidates.intersectWith(std.EnumSet(Trace).initMany(&[_]Trace{ .horiz, .c_F, .c_L }));

    return candidates;
}

fn printTime(comptime size: usize, board: *const Mainboard(size)) usize {
    var total: usize = 0;
    for (0..size) |row| {
        for (0..size) |col| {
            const position_factor = row + 1 + col * 1000;
            const base_time: usize = switch (board[row][col]) {
                '|' => 2,
                '-' => 3,
                'F' => 5,
                '7' => 7,
                'L' => 11,
                'J' => 13,
                else => 0, // ignore
            };
            total += base_time * position_factor;
        }
    }
    return total;
}

// parses input at compile time
fn parseInput(comptime input: []const u8) Mainboard(140) {
    const trimmed = std.mem.trim(u8, input, &std.ascii.whitespace);
    var lines = std.mem.tokenizeScalar(u8, trimmed, '\n');

    var mb: Mainboard(140) = undefined;
    inline for (0..140) |row| {
        @memcpy(&mb[row], lines.next().?);
    }
    return mb;
}

pub fn main(init: std.process.Init) !void {
    var stdout_buffer: [1024]u8 = undefined;
    var stdout_writer = std.Io.File.stdout().writer(init.io, &stdout_buffer);
    var stdout = &stdout_writer.interface;

    var mb = parseInput(puzzle_input);
    const part1_solution, const part2_solution = solve(
        mb.len,
        &mb,
    );

    try stdout.print("Part 1: {d}\n", .{part1_solution});
    try stdout.print("Part 2: {d}\n", .{part2_solution});
    try stdout.flush();
}

fn printBoard(comptime size: usize, board: *Mainboard(size)) void {
    for (0..board.len) |row| {
        for (0..board[0].len) |col| {
            std.debug.print("{c}", .{board[row][col]});
        }
        std.debug.print("\n", .{});
    }
    std.debug.print("\n", .{});
}

test "part 1 test input" {
    var board: Mainboard(6) = .{
        "...#..".*,
        "......".*,
        "F...F.".*,
        "L..7..".*,
        "......".*,
        "...#..".*,
    };
    const expected = 290521;

    const got, _ = solve(board.len, &board);
    try std.testing.expectEqual(expected, got);
}

test "print time small board" {
    const traces: Mainboard(3) = .{
        "F-7".*,
        "|#|".*,
        "L-J".*,
    };
    const expected = 50104;

    const got = printTime(traces.len, &traces);
    try std.testing.expectEqual(expected, got);
}

test "print time large board" {
    const traces: Mainboard(10) = .{
        "F7F-.....7".*,
        "|||F..|L..".*,
        "..||FJL-..".*,
        "...LJF-..J".*,
        "L..7#L..-7".*,
        "F..JF-.F7|".*,
        "|F7#L..|||".*,
        "|||F...JLJ".*,
        "||||..---7".*,
        "LJLJL----J".*,
    };
    const expected = 1853455;

    const got = printTime(traces.len, &traces);
    try std.testing.expectEqual(expected, got);
}

fn benchSolve(_: std.mem.Allocator) void {
    // var fba = std.heap.FixedBufferAllocator.init(&alloc_buf);
    // const allocator = fba.allocator();

    var mb = parseInput(puzzle_input);
    std.mem.doNotOptimizeAway(solve(140, &mb));

    // fba.reset();
}

test "bench" {
    const zbench = @import("zbench");
    var bench = zbench.Benchmark.init(std.testing.allocator, .{});
    defer bench.deinit();

    try bench.add("solve part 1 and 2", benchSolve, .{});
    try bench.run(std.testing.io, .stdout());
}

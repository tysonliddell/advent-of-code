const std = @import("std");

const alloc_buffer_size = 1024 * 1024;
var alloc_buf: [alloc_buffer_size]u8 = undefined;
const puzzle_input = @embedFile("day08");

const Parameters = struct {
    seed: []const u8,
    pw_start: usize,
    pw_length: usize,
};

fn solve(gpa: std.mem.Allocator, input: []const u8) ![2][]const u8 {
    var params = try parseInput(input);

    const pw_buffer = try gpa.alloc(u8, params.pw_length);
    try solvePart1(params, pw_buffer);

    params.pw_start += 100_000_000_000_000;
    const pw_buffer2 = try gpa.alloc(u8, params.pw_length);
    try solvePart1(params, pw_buffer2);

    const part1_solution = pw_buffer;
    const part2_solution = pw_buffer2;

    return .{ part1_solution, part2_solution };
}

fn solvePart1(params: Parameters, result_buf: []u8) !void {
    std.debug.assert(result_buf.len == params.pw_length);
    for (0..params.pw_length) |i| {
        result_buf[i] = try get_char_at_pos(params.seed, params.pw_start + i);
    }
}

fn get_char_at_pos(seed: []const u8, loc: usize) !u8 {
    if (loc <= seed.len) {
        return seed[loc - 1];
    }

    // characters are added from the seed with lengths growing as follows:
    // +1, +2, +3, ... as each step increases. Since 1+2+...+n = N(N+1)/2 we
    // want something like: loc = seed.length + N(N+1)/2
    // to get the same value from an earlier location. E.g. for a seed of length
    // 5 and a position of 60 we can solve:
    //     60            = 5  +  N(N+1)/2
    //     55            = N(N+1)/2
    // <=> 110           = N^2 + N
    // <=> N^2 + N - 110 = 0
    //  =>             N = (-1+sqrt(1-4*(-110)))/2
    //  =>             N = (-1+sqrt(1+4*110))/2
    // where N is the step number.
    //
    // ceil/floor identies mean that ceil((-1 + sqrt(1 + 8x)) / 2) = floor((sqrt(8x) + 1) / 2)
    // for all non-negative integers x. This allows us to do all calculations with faster
    // non-float operations.
    const step_number: usize = @divFloor(std.math.sqrt(8 * (loc - seed.len)) + 1, 2);
    const new_high = seed.len + (step_number * (step_number + 1)) / 2;

    const offset = new_high - loc;
    const previous_loc = step_number + offset;

    return get_char_at_pos(seed, previous_loc);
}

fn parseInput(input: []const u8) !Parameters {
    const trimmed = std.mem.trim(u8, input, &std.ascii.whitespace);
    var lines = std.mem.tokenizeScalar(u8, trimmed, '\n');
    return .{
        .seed = std.mem.cutPrefix(u8, lines.next().?, "Seed: ").?,
        .pw_start = try std.fmt.parseUnsigned(usize, std.mem.cutPrefix(u8, lines.next().?, "Password start: ").?, 10),
        .pw_length = try std.fmt.parseUnsigned(usize, std.mem.cutPrefix(u8, lines.next().?, "Password length: ").?, 10),
    };
}

pub fn main(init: std.process.Init) !void {
    var stdout_buffer: [1024]u8 = undefined;
    var stdout_writer = std.Io.File.stdout().writer(init.io, &stdout_buffer);
    var stdout = &stdout_writer.interface;

    var fba = std.heap.FixedBufferAllocator.init(&alloc_buf);
    const part1_solution, const part2_solution = try solve(
        fba.allocator(),
        puzzle_input,
    );

    try stdout.print("Part 1: {s}\n", .{part1_solution});
    try stdout.print("Part 2: {s}\n", .{part2_solution});
    try stdout.flush();
}

test "part 1 test input" {
    const test_input =
        \\Seed: abcde
        \\Password start: 60
        \\Password length: 8
    ;
    const expected = "dceacbed";

    const got = (try solve(std.testing.allocator, test_input));
    defer std.testing.allocator.free(got[0]);
    defer std.testing.allocator.free(got[1]);

    try std.testing.expectEqualStrings(expected, got[0]);
}

test "get_char_at_pos" {
    const seed = "abcde";

    const test_cases = [_]struct { loc: usize, expected: u8 }{
        .{ .loc = 1, .expected = 'a' },
        .{ .loc = 5, .expected = 'e' },
        .{ .loc = 6, .expected = 'a' },
        .{ .loc = 7, .expected = 'c' },
        .{ .loc = 8, .expected = 'b' },
        .{ .loc = 9, .expected = 'e' },
        .{ .loc = 10, .expected = 'd' },
        .{ .loc = 59, .expected = 'c' },
        .{ .loc = 60, .expected = 'd' },
        .{ .loc = 61, .expected = 'c' },
        .{ .loc = 62, .expected = 'e' },
        .{ .loc = 63, .expected = 'a' },
    };

    for (test_cases) |tc| {
        const got = try get_char_at_pos(seed, tc.loc);
        try std.testing.expectEqual(tc.expected, got);
    }
}

fn benchSolve(_: std.mem.Allocator) void {
    var fba = std.heap.FixedBufferAllocator.init(&alloc_buf);
    const allocator = fba.allocator();

    std.mem.doNotOptimizeAway(solve(
        allocator,
        puzzle_input,
    ) catch @panic("error solving"));

    fba.reset();
}

test "bench" {
    const zbench = @import("zbench");
    var bench = zbench.Benchmark.init(std.testing.allocator, .{});
    defer bench.deinit();

    try bench.add("solve part 1 and 2", benchSolve, .{});
    try bench.run(std.testing.io, .stdout());
}

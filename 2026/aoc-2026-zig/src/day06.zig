const std = @import("std");

const alloc_buffer_size = 1024 * 1024;
var alloc_buf: [alloc_buffer_size]u8 = undefined;
const puzzle_input = @embedFile("day06");
const max_num_nodes = 3000;
const max_connections_per_node = 4;

const Graph = std.ArrayList(std.ArrayList(u32));

fn solve(gpa: std.mem.Allocator, input: []const u8) ![2]u64 {
    // var graph, const num_nodes = try parseInput(gpa, input);
    var graph = try parseInput(gpa, input);
    defer {
        for (graph.items) |*al| {
            al.deinit(gpa);
        }
        graph.deinit(gpa);
    }

    var corners: std.ArrayList(u32) = .empty;
    defer corners.deinit(gpa);
    for (graph.items[0..], 0..) |nbhrs, node| {
        if (nbhrs.items.len == 2) {
            try corners.append(gpa, @intCast(node));
        }
    }
    std.debug.assert(corners.items.len == 4);

    var front: [4]std.bit_set.Array(usize, max_num_nodes) = @splat(.empty);
    var seen: [4]std.bit_set.Array(usize, max_num_nodes) = @splat(.empty);

    for (0..4) |i| {
        front[i].set(corners.items[i]);
        seen[i].set(corners.items[i]);
    }

    var part1_solution: u64 = 0;
    const part2_solution: u64 = 0;
    while (true) {
        const intersection = front[0].intersectWith(front[1]).intersectWith(front[2]).intersectWith(front[3]);
        std.debug.assert(intersection.count() <= 1);
        if (intersection.count() == 1) {
            part1_solution = intersection.findFirstSet().?;
            break;
        }

        for (0..4) |i| {
            // get nbhrs that have not been seen
            var new_front: std.bit_set.Array(usize, max_num_nodes) = .empty;
            var iter = front[i].iterator(.{});
            while (iter.next()) |n| {
                for (graph.items[n].items) |nbhr| {
                    if (!seen[i].isSet(nbhr)) {
                        new_front.set(nbhr);
                        seen[i].set(nbhr);
                    }
                }
            }
            front[i] = new_front;
            std.debug.assert(new_front.count() > 0);
        }
    }

    return [2]u64{ part1_solution, part2_solution };
}

fn parseInput(gpa: std.mem.Allocator, input: []const u8) !Graph {
    var connections = try std.ArrayList(std.ArrayList(u32)).initCapacity(gpa, max_num_nodes);
    for (0..max_num_nodes) |_| {
        const node_list = try std.ArrayList(u32).initCapacity(gpa, max_connections_per_node);
        connections.appendAssumeCapacity(node_list);
    }

    var lines = std.mem.tokenizeScalar(u8, input, '\n');
    while (lines.next()) |line| {
        var parts = std.mem.splitScalar(u8, line, '-');
        const from = try std.fmt.parseInt(u32, parts.next().?, 10);

        var to_iter = std.mem.splitScalar(u8, parts.next().?, ',');
        while (to_iter.next()) |to_string| {
            const to = try std.fmt.parseInt(u32, to_string, 10);
            connections.items[from].appendAssumeCapacity(to);
            connections.items[to].appendAssumeCapacity(from);
        }
    }

    return connections;
}

pub fn main(init: std.process.Init) !void {
    var stdout_buffer: [1024]u8 = undefined;
    var stdout_writer = std.Io.File.stdout().writer(init.io, &stdout_buffer);
    var stdout = &stdout_writer.interface;

    var fba = std.heap.FixedBufferAllocator.init(&alloc_buf);
    const part1_solution, const part2_solution = try solve(fba.allocator(), puzzle_input);

    try stdout.print("Part 1: {d}\n", .{part1_solution});
    try stdout.print("Part 2: {d}\n", .{part2_solution});
    try stdout.flush();
}

test "part 1 test input" {
    const test_input = "7-8\n6-9,8\n1-4,6\n5-7,6,2\n9-2,4\n3-1\n8-3\n";
    const expected = 6;

    const got = (try solve(std.testing.allocator, test_input))[0];

    try std.testing.expectEqual(expected, got);
}

fn benchSolve(_: std.mem.Allocator) void {
    var fba = std.heap.FixedBufferAllocator.init(&alloc_buf);
    const allocator = fba.allocator();

    std.mem.doNotOptimizeAway(solve(allocator, puzzle_input) catch @panic("error solving"));
}

test "bench" {
    const zbench = @import("zbench");
    var bench = zbench.Benchmark.init(std.testing.allocator, .{});
    defer bench.deinit();

    try bench.add("solve part 1 and 2", benchSolve, .{});
    try bench.run(std.testing.io, .stdout());
}

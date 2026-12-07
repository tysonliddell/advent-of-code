const std = @import("std");

const alloc_buffer_size = 1024 * 1024;
var alloc_buf: [alloc_buffer_size]u8 = undefined;
const puzzle_input = @embedFile("day07");

const max_num_ids = 1000;

const Location = union(enum) {
    direct: struct { id: u32, coords: [2]i32 },
    relative: struct { id: u32, rel_id: u32, delta: [2]i32 },
    between: struct { id: u32, between_id1: u32, between_id2: u32 },
};

const SymbolTable = struct {
    table: std.StringHashMap(u32),

    pub fn lookupOrAddAssumeCapacity(self: *@This(), name: []const u8) u32 {
        const entry = self.table.getOrPutAssumeCapacity(name);
        if (!entry.found_existing) {
            entry.value_ptr.* = self.table.count() - 1;
        }
        return entry.value_ptr.*;
    }
};

fn solve(gpa: std.mem.Allocator, input: []const u8) ![2][2]i32 {
    var locations: [max_num_ids]Location = undefined;
    const shovel_id = try parseInput(gpa, input, &locations);
    const part1_solution = getCoords(shovel_id, &locations);
    return .{ part1_solution, .{ 3, 4 } };
}

// recusively get coordinates of an id, replacing indirect locations with direct
// locations along the way to improve performance
fn getCoords(id: u32, locations: *[max_num_ids]Location) [2]i32 {
    return switch (locations[id]) {
        .direct => |l| l.coords,
        .between => |l| blk: {
            const p1 = getCoords(l.between_id1, locations);
            const p2 = getCoords(l.between_id2, locations);
            const new_loc = Location{ .direct = .{
                .id = id,
                .coords = .{ @divExact(p1[0] + p2[0], 2), @divExact(p1[1] + p2[1], 2) },
            } };
            locations[id] = new_loc;
            break :blk new_loc.direct.coords;
        },
        .relative => |l| blk: {
            const rel_pos = getCoords(l.rel_id, locations);
            const dx, const dy = l.delta;
            const new_loc = Location{ .direct = .{
                .id = id,
                .coords = .{ rel_pos[0] + dx, rel_pos[1] + dy },
            } };
            locations[id] = new_loc;
            break :blk new_loc.direct.coords;
        },
    };
}

// For efficiency reasons, we want the Location lookup logic to use an array
// rather than a hash table, because generating a hash is more expensive than a
// direct array lookup by index. To do this we use a symbol table to map each id
// string to a numeric id to index into to array.
fn parseInput(gpa: std.mem.Allocator, input: []const u8, location_output: *[max_num_ids]Location) !u32 {
    var ids = SymbolTable{
        .table = std.StringHashMap(u32).init(gpa),
    };
    defer ids.table.deinit();
    try ids.table.ensureTotalCapacity(max_num_ids);

    const trimmed = std.mem.trim(u8, input, &std.ascii.whitespace);
    var lines = std.mem.tokenizeScalar(u8, trimmed, '\n');
    while (lines.next()) |line| {
        const id, const location = try parseLine(line, &ids);
        location_output[id] = location;
    }
    return ids.lookupOrAddAssumeCapacity("SHOVEL");
}

fn parseLine(line: []const u8, ids: *SymbolTable) !struct { u32, Location } {
    var buffer: [6][]const u8 = undefined;
    var tokens = std.ArrayList([]const u8).initBuffer(&buffer);
    var tok_it = std.mem.splitScalar(u8, line, ' ');
    while (tok_it.next()) |tok| {
        tokens.appendAssumeCapacity(tok);
    }

    var id: u32 = 0;
    const location = switch (tokens.items.len) {
        4 => blk: {
            id = ids.lookupOrAddAssumeCapacity(tokens.items[0]);
            const coords = tokens.items[3];
            var it = std.mem.splitScalar(u8, coords, ',');
            const x = try std.fmt.parseInt(i32, it.next().?, 10);
            const y = try std.fmt.parseInt(i32, it.next().?, 10);
            break :blk Location{ .direct = .{ .id = id, .coords = .{ x, y } } };
        },
        5 => blk: {
            id = ids.lookupOrAddAssumeCapacity(tokens.items[0]);
            const delta = tokens.items[2];
            const relative_id = ids.lookupOrAddAssumeCapacity(tokens.items[4]);
            var it = std.mem.splitScalar(u8, delta, ',');
            const x = try std.fmt.parseInt(i32, it.next().?, 10);
            const y = try std.fmt.parseInt(i32, it.next().?, 10);
            break :blk Location{ .relative = .{ .id = id, .delta = .{ x, y }, .rel_id = relative_id } };
        },
        6 => blk: {
            id = ids.lookupOrAddAssumeCapacity(tokens.items[0]);
            const between_id1 = ids.lookupOrAddAssumeCapacity(tokens.items[3]);
            const between_id2 = ids.lookupOrAddAssumeCapacity(tokens.items[5]);
            break :blk Location{ .between = .{ .id = id, .between_id1 = between_id1, .between_id2 = between_id2 } };
        },
        else => unreachable,
    };

    return .{ id, location };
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

    try stdout.print("Part 1: {any}\n", .{part1_solution});
    try stdout.print("Part 2: {any}\n", .{part2_solution});
    try stdout.flush();
}

test "part 1 test input" {
    const test_input =
        \\A is at 10606,13707
        \\B is +17,-161 from A
        \\C is -91,+60 from D
        \\E is at 10379,13888
        \\G is +0,-0 from H
        \\SHOVEL is between F and C
        \\F is at 9960,13817
        \\D is between E and B
    ;
    const expected = [2]i32{ 10185, 13797 };

    const got = (try solve(std.testing.allocator, test_input))[0];

    try std.testing.expectEqual(expected, got);
}

fn benchSolve(_: std.mem.Allocator) void {
    var fba = std.heap.FixedBufferAllocator.init(&alloc_buf);
    const allocator = fba.allocator();

    std.mem.doNotOptimizeAway(solve(
        allocator,
        puzzle_input,
    ) catch @panic("error solving"));
}

test "bench" {
    const zbench = @import("zbench");
    var bench = zbench.Benchmark.init(std.testing.allocator, .{});
    defer bench.deinit();

    try bench.add("solve part 1 and 2", benchSolve, .{});
    try bench.run(std.testing.io, .stdout());
}

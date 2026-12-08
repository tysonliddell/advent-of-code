const std = @import("std");

const alloc_buffer_size = 1024 * 1024;
var alloc_buf: [alloc_buffer_size]u8 = undefined;
const puzzle_input = @embedFile("day07");

const max_num_ids = 1000;
const const_col_y = max_num_ids - 1;
const const_col_x = const_col_y - 1;
const max_num_equations = 1000;

const EquationCoefficients = [max_num_ids]i64;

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

fn solve(gpa: std.mem.Allocator, input: []const u8) ![2]?[2]i64 {
    var locations: [max_num_ids]std.ArrayList(Location) = @splat(.empty);
    defer for (&locations) |*al| al.deinit(gpa);

    var coefficient_matrix: [max_num_equations]EquationCoefficients = @splat(@splat(0));

    const shovel_id, const x_id = try parseInput(gpa, input, &coefficient_matrix);

    integerGaussianEliminationRREF(&coefficient_matrix);
    const shovel_row_num = getCoeffRowIdFromRREF(&coefficient_matrix, shovel_id);
    const x_row_num = getCoeffRowIdFromRREF(&coefficient_matrix, x_id);

    var result = [2]?[2]i64{ null, null };
    if (shovel_row_num) |row| {
        const shovel_row_coefficients = coefficient_matrix[row];
        const shovel_x = @divExact(shovel_row_coefficients[const_col_x], shovel_row_coefficients[shovel_id]);
        const shovel_y = @divExact(shovel_row_coefficients[const_col_y], shovel_row_coefficients[shovel_id]);
        result[0] = [2]i64{ shovel_x, shovel_y };
    }
    if (x_row_num) |row| {
        const x_row_coefficients = coefficient_matrix[row];
        const x_x = @divExact(x_row_coefficients[const_col_x], x_row_coefficients[x_id]);
        const x_y = @divExact(x_row_coefficients[const_col_y], x_row_coefficients[x_id]);
        result[1] = [2]i64{ x_x, x_y };
    }

    return result;
}

fn getCoeffRowIdFromRREF(rref: *const [max_num_equations]EquationCoefficients, coeff_id: u32) ?usize {
    for (0..rref.len) |row| {
        if (rref[row][coeff_id] != 0) {
            return row;
        }
    }
    return null;
}

fn integerGaussianEliminationRREF(coefficients: []EquationCoefficients) void {
    const num_cols = coefficients[0].len;
    // reduce to row echelon form
    outer: for (0..coefficients.len) |row| {
        // find the next non-zero column
        const col = blk: for (row..num_cols) |col| {
            for (row..coefficients.len) |r| {
                if (coefficients[r][col] != 0) {
                    // TODO: make this more lightweight be changing `coefficients` to [][]i64.
                    // right now the entire row is copied, but we can just sway the row instead.
                    std.mem.swap(EquationCoefficients, &coefficients[row], &coefficients[r]);
                    break :blk col;
                }
            }
        } else break :outer; // done: we are now in in REF

        // process rows below pivot row
        const pivot = coefficients[row][col];
        for (row + 1..coefficients.len) |r| {
            if (coefficients[r][col] != 0) {
                // process row
                // 1. premultiply pivot row and current row
                const pivot2 = coefficients[r][col];
                const lcm: i64 = @intCast(std.math.lcm(@abs(pivot), @abs(pivot2)));
                for (col..num_cols) |j| {
                    coefficients[row][j] *= @divExact(lcm, pivot);
                    coefficients[r][j] *= @divExact(lcm, pivot2);
                }

                // 2. sub one row from the other
                for (col..num_cols) |j| {
                    coefficients[r][j] -= coefficients[row][j];
                }

                // 3. un-multiply main pivot row
                for (col..num_cols) |j| {
                    coefficients[row][j] = @divExact(coefficients[row][j], @divExact(lcm, pivot));
                }
            }
        }
    }

    // reduce to reduced row echelon form
    for (0..coefficients.len) |i| {
        const row = coefficients.len - i - 1;
        const col = blk: for (0..num_cols) |col| {
            if (coefficients[row][col] != 0) {
                break :blk col;
            }
        } else continue; // skip row
        const pivot = coefficients[row][col];

        // process rows above pivot row
        for (0..row) |r| {
            if (coefficients[r][col] != 0) {
                // process row
                // 1. premultiply pivot row and current row
                const pivot2 = coefficients[r][col];
                const lcm: i64 = @intCast(std.math.lcm(@abs(pivot), @abs(pivot2)));
                for (0..num_cols) |j| {
                    coefficients[row][j] *= @divExact(lcm, pivot);
                    coefficients[r][j] *= @divExact(lcm, pivot2);
                }

                // 2. sub one row from the other
                for (col..num_cols) |j| {
                    coefficients[r][j] -= coefficients[row][j];
                }

                // 3. un-multiply main pivot row
                for (col..num_cols) |j| {
                    coefficients[row][j] = @divExact(coefficients[row][j], @divExact(lcm, pivot));
                }
            }
        }
    }
}

fn parseInput(gpa: std.mem.Allocator, input: []const u8, equation_output: *[max_num_equations]EquationCoefficients) ![2]u32 {
    var ids = SymbolTable{
        .table = std.StringHashMap(u32).init(gpa),
    };
    defer ids.table.deinit();
    try ids.table.ensureTotalCapacity(max_num_ids);

    const trimmed = std.mem.trim(u8, input, &std.ascii.whitespace);
    var lines = std.mem.tokenizeScalar(u8, trimmed, '\n');
    var eqn_number: usize = 0;
    while (lines.next()) |line| : (eqn_number += 1) {
        _, const location = try parseLine(line, &ids);
        switch (location) {
            .direct => |loc| {
                equation_output[eqn_number][loc.id] = 1;
                equation_output[eqn_number][const_col_x] = loc.coords[0];
                equation_output[eqn_number][const_col_y] = loc.coords[1];
            },
            .relative => |loc| {
                equation_output[eqn_number][loc.id] = 1;
                equation_output[eqn_number][loc.rel_id] = -1;
                equation_output[eqn_number][const_col_x] = loc.delta[0];
                equation_output[eqn_number][const_col_y] = loc.delta[1];
            },
            .between => |loc| {
                equation_output[eqn_number][loc.id] = 2;
                equation_output[eqn_number][loc.between_id1] = -1;
                equation_output[eqn_number][loc.between_id2] = -1;
            },
        }
    }
    return .{ ids.lookupOrAddAssumeCapacity("SHOVEL"), ids.lookupOrAddAssumeCapacity("X") };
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
    const expected = [2]i64{ 10185, 13797 };

    const got = (try solve(std.testing.allocator, test_input))[0].?;

    try std.testing.expectEqual(expected, got);
}

test "circular dependency test input" {
    // A...S...C...D...... layout
    // This can't be solved with a graph-based approach. Will need to move to
    // solving a linear system like this instead:
    //      1  0  0  0  0  0  0
    //      1  -2 1  0  0  0  0
    //      0  1  -2 1  0  0  0
    //      0  0  0  1  0  0  3
    //      0  0  0  1  -2 1  0     // irrelevant equation for solution
    const test_input =
        \\A is at 0,0
        \\SHOVEL is between A and C
        \\C is between SHOVEL and D
        \\D is at 0,3
        \\E is between D and F
    ;

    // 1  0  0  0  0  0  0
    // 0  -6 0  0  0  0  -6
    // 0  0  -3 0  0  0  -6
    // 0  0  0  1  0  0  3
    // 0  0  0  0  -2 1  -3

    const expected = [2]i64{ 0, 1 };

    const got = (try solve(std.testing.allocator, test_input))[0].?;

    try std.testing.expectEqual(expected, got);
}

test "integer gaussian elimination" {
    //      1  0  0  0  0  0  0
    //      1  -2 1  0  0  0  0
    //      0  1  -2 1  0  0  0
    //      0  0  0  1  0  0  3
    //      0  0  0  1  -2 1  0
    var matrix: [5]EquationCoefficients = @splat(@splat(0));
    // zig fmt: off
    matrix[0][0] = 1;
    matrix[1][0] = 1; matrix[1][1] = -2; matrix[1][2] = 1;
    matrix[2][1] = 1; matrix[2][2] = -2; matrix[2][3] = 1;
    matrix[3][3] = 1; matrix[3][6] = 3;
    matrix[4][3] = 1; matrix[4][4] = -2; matrix[4][5] = 1;
    // zig fmt: on

    //      1  0  0  0  0  0  0
    //      0  -2 1  0  0  0  0
    //      0  0  -3 0  0  0  0
    //      0  0  0  2  0  0  6
    //      0  0  0  0  -2 1  -3
    integerGaussianEliminationRREF(&matrix);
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

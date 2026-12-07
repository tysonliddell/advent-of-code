const std = @import("std");
const Complex = std.math.Complex(f64);

const alloc_buffer_size = 1024 * 1024;
var alloc_buf: [alloc_buffer_size]u8 = undefined;
const puzzle_input = @embedFile("day06");
const max_num_nodes = 3000;
const max_square_grid_width = std.math.sqrt(max_num_nodes);
const max_connections_per_node = 4;

const Graph = std.ArrayList(std.ArrayList(u32));

fn solve(gpa: std.mem.Allocator, input: []const u8, orientation: [3][2]u32, part2_target: u32) !struct { u64, [2]u32 } {
    var graph = try parseInput(gpa, input);
    defer {
        for (graph.items) |*al| {
            al.deinit(gpa);
        }
        graph.deinit(gpa);
    }
    const part1_solution, const corner_node = try solve_part1(gpa, &graph);
    const part2_solution = solve_part2(&graph, corner_node, orientation, part2_target);

    return .{ part1_solution, part2_solution };
}

fn solve_part1(gpa: std.mem.Allocator, graph: *const Graph) !struct { u64, u32 } {
    var corners: std.ArrayList(u32) = .empty;
    defer corners.deinit(gpa);
    for (graph.items[0..], 0..) |nhbrs, node| {
        if (nhbrs.items.len == 2) {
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
    while (true) {
        const intersection = front[0].intersectWith(front[1]).intersectWith(front[2]).intersectWith(front[3]);
        std.debug.assert(intersection.count() <= 1);
        if (intersection.count() == 1) {
            part1_solution = intersection.findFirstSet().?;
            break;
        }

        for (0..4) |i| {
            // get nhbrs that have not been seen
            var new_front: std.bit_set.Array(usize, max_num_nodes) = .empty;
            var iter = front[i].iterator(.{});
            while (iter.next()) |n| {
                for (graph.items[n].items) |nhbr| {
                    if (!seen[i].isSet(nhbr)) {
                        new_front.set(nhbr);
                        seen[i].set(nhbr);
                    }
                }
            }
            front[i] = new_front;
            std.debug.assert(new_front.count() > 0);
        }
    }

    return .{ part1_solution, corners.items[0] };
}

fn solve_part2(graph: *const Graph, corner_node: u32, orientation: [3][2]u32, part2_target: u32) [2]u32 {
    var lattice_coords = getLatticeCoords(graph, corner_node, [4]u32{ 1, 2, 3, part2_target });
    const orientation_coords: [3]Complex = .{
        Complex.init(orientation[0][1], orientation[0][0]),
        Complex.init(orientation[1][1], orientation[1][0]),
        Complex.init(orientation[2][1], orientation[2][0]),
    };

    const target_transformed = transform_lattice(orientation_coords, lattice_coords) orelse blk: {
        // could not fit lattice to orientation provided. flip lattice over and
        // recalculate
        lattice_coords[0] = lattice_coords[0].conjugate();
        lattice_coords[1] = lattice_coords[1].conjugate();
        lattice_coords[2] = lattice_coords[2].conjugate();
        lattice_coords[3] = lattice_coords[3].conjugate();
        break :blk transform_lattice(orientation_coords, lattice_coords).?;
    };

    return [2]u32{ @trunc(target_transformed.im), @trunc(target_transformed.re) };
}

// lay the lattice down against a recangular grid to determine the coords of
// four node ids relative to the internal latice coords.
fn getLatticeCoords(graph: *const Graph, top_left_corner_node: u32, node_ids: [4]u32) [4]Complex {
    var coord_matrix: [max_square_grid_width][max_square_grid_width]u32 = @splat(@splat(0));
    var seen: std.bit_set.Array(usize, max_num_nodes) = .empty;

    // fill in the top row of the coordinates matrix with one edge of the lattice
    coord_matrix[0][0] = top_left_corner_node;
    seen.set(top_left_corner_node);
    var grid_width: usize = 1;
    var prev_node = top_left_corner_node;
    var curr_node = graph.items[top_left_corner_node].items[0];
    while (true) {
        coord_matrix[0][grid_width] = curr_node;
        seen.set(curr_node);
        grid_width += 1;
        if (graph.items[curr_node].items.len == 2) {
            // reached end of line
            break;
        }

        // get next nhbr on edge
        for (graph.items[curr_node].items) |n| {
            if (n != prev_node and graph.items[n].items.len <= 3) {
                prev_node = curr_node;
                curr_node = n;
                break;
            }
        }
    }

    // unroll the rest of the lattice to fill in the rest of the matrix
    for (1..grid_width) |row| {
        for (0..grid_width) |col| {
            prev_node = coord_matrix[row - 1][col];
            for (graph.items[prev_node].items) |nhbr| {
                if (!seen.isSet(nhbr)) {
                    coord_matrix[row][col] = nhbr;
                    seen.set(nhbr);
                    break;
                }
            }
        }
    }

    // we might be able to remove this check by looking for the node ids while
    // building them matrix, but this code is simpler (and make good use of the
    // CPU cache)
    var result: [4]Complex = undefined;
    for (0..grid_width) |row| {
        for (0..grid_width) |col| {
            inline for (0..4) |i| {
                if (coord_matrix[row][col] == node_ids[i]) {
                    result[i] = Complex.init(@floatFromInt(col), @floatFromInt(row));
                }
            }
        }
    }

    return result;
}

fn transform_lattice(orientation: [3]Complex, lattice_coords: [4]Complex) ?Complex {
    const p1, const p2, const p3 = orientation;
    const p1_lat, const p2_lat, const p3_lat, const pt_lat = lattice_coords;

    // Note: p3 is not used because the solution (conceptually) flips the
    // lattice upside down and tries again if it doesn't fit. We might be able
    // to use p3 to make this unneccessary, or maybe I just got lucky with my
    // puzzle input.
    _ = p3;
    _ = p3_lat;

    // Transformation to map lattice coords to provided orientation
    // ------------------------------------------------------------
    // step 1: translate lattice so that id 1 agrees in both coordinate systems
    const origin = p1.sub(p1_lat);
    var ptl_transformed = pt_lat.add(origin);

    // step 2: rotate lattice about id1 so that id2 is in the correct place
    var p2_transformed = p2_lat.add(origin);
    var rotation_needed = Complex.init(1, 0);
    for (0..4) |_| {
        if (std.meta.eql(p2_transformed, p2)) {
            break;
        }
        // rotate 90 degrees anticlockwise about id1
        p2_transformed = p2_transformed.sub(p1).mulbyi().add(p1);
        rotation_needed = rotation_needed.mulbyi();
        ptl_transformed = ptl_transformed.sub(p1).mulbyi().add(p1);
    } else {
        // could not rotate p2 into position
        return null;
    }

    return ptl_transformed;

    // Note: possibly buggy code. Not needed anymore
    // // step 3: flip about the line between points 1 and 2 if needed
    // const p3_transformed = p3_lat.add(origin).sub(p1).mul(rotation_needed).add(p1);
    // if (!std.meta.eql(p3_transformed, p3)) {
    //     std.debug.print("Reflection\n", .{});
    //     ptl_transformed = ptl_transformed.sub(p1).div(p2.sub(p1)).conjugate().mul(p2.sub(p1)).add(p1);
    // }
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
    const part1_solution, const part2_solution = try solve(
        fba.allocator(),
        puzzle_input,
        .{ .{ 47, 30 }, .{ 29, 59 }, .{ 56, 35 } },
        2026,
    );

    try stdout.print("Part 1: {d}\n", .{part1_solution});
    try stdout.print("Part 2: {any}\n", .{part2_solution});
    try stdout.flush();
}

test "part 1 test input" {
    const test_input = "7-8\n6-9,8\n1-4,6\n5-7,6,2\n9-2,4\n3-1\n8-3\n";
    const orientation = [3][2]u32{ .{ 11, 20 }, .{ 10, 22 }, .{ 12, 20 } };
    const expected = 6;

    const got = (try solve(std.testing.allocator, test_input, orientation, 7)).@"0";

    try std.testing.expectEqual(expected, got);
}

test "part 2 test input" {
    const test_input = "7-8\n6-9,8\n1-4,6\n5-7,6,2\n9-2,4\n3-1\n8-3\n";
    const orientation = [3][2]u32{ .{ 11, 20 }, .{ 10, 22 }, .{ 12, 20 } };
    const expected = [2]u32{ 12, 22 };

    const got = (try solve(std.testing.allocator, test_input, orientation, 7)).@"1";

    try std.testing.expectEqual(expected, got);
}

fn benchSolve(_: std.mem.Allocator) void {
    var fba = std.heap.FixedBufferAllocator.init(&alloc_buf);
    const allocator = fba.allocator();

    std.mem.doNotOptimizeAway(solve(
        allocator,
        puzzle_input,
        .{ .{ 47, 30 }, .{ 29, 59 }, .{ 56, 35 } },
        2026,
    ) catch @panic("error solving"));
}

test "bench" {
    const zbench = @import("zbench");
    var bench = zbench.Benchmark.init(std.testing.allocator, .{});
    defer bench.deinit();

    try bench.add("solve part 1 and 2", benchSolve, .{});
    try bench.run(std.testing.io, .stdout());
}

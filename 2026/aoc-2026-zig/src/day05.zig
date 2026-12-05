const std = @import("std");

const alloc_buffer_size = 1024 * 1024;
var alloc_buf: [alloc_buffer_size]u8 = undefined;
const puzzle_input = @embedFile("day05");
const max_buttons = 10;
const screen_max_digits = 4;
const screen_max_value = std.math.pow(u64, 10, screen_max_digits) - 1;
const cache_miss = std.math.maxInt(u64);

fn solve(mv: *Microwave, gpa: std.mem.Allocator) ![2]u64 {
    var seen: std.array_hash_map.Auto(u64, void) = .empty;
    defer seen.deinit(gpa);

    var part1_solution: u64 = 0;

    try seen.put(gpa, 0, {});
    for (0..mv.buttons.items.len) |i| {
        mv.screen = 0;
        try mv.push_button(i);
        if (!seen.contains(mv.screen)) {
            part1_solution += mv.screen;
            try seen.put(gpa, mv.screen, {});
        }
    }

    for (0..mv.buttons.items.len) |i| {
        for (0..mv.buttons.items.len) |j| {
            mv.screen = 0;
            try mv.push_button(i);
            try mv.push_button(j);
            if (!seen.contains(mv.screen)) {
                part1_solution += mv.screen;
                try seen.put(gpa, mv.screen, {});
            }
        }
    }

    for (0..mv.buttons.items.len) |i| {
        for (0..mv.buttons.items.len) |j| {
            for (0..mv.buttons.items.len) |k| {
                mv.screen = 0;
                try mv.push_button(i);
                try mv.push_button(j);
                try mv.push_button(k);
                if (!seen.contains(mv.screen)) {
                    part1_solution += mv.screen;
                    try seen.put(gpa, mv.screen, {});
                }
            }
        }
    }

    // try more than 3 button pushes. keep trying until no new screen values
    // observed.
    var new_seen: std.array_hash_map.Auto(u64, void) = .empty;
    defer new_seen.deinit(gpa);
    var extra_screens_sum: u64 = 0;
    while (true) {
        const curr_screens = seen.keys();
        new_seen.clearRetainingCapacity();

        for (curr_screens) |screen| {
            for (0..mv.buttons.items.len) |i| {
                mv.screen = screen;
                try mv.push_button(i);
                if (!seen.contains(mv.screen) and !new_seen.contains(mv.screen)) {
                    extra_screens_sum += mv.screen;
                    try new_seen.put(gpa, mv.screen, {});
                }
            }
        }

        if (new_seen.entries.len == 0) {
            break;
        } else {
            for (new_seen.keys()) |screen| {
                try seen.put(gpa, screen, {});
            }
        }
    }

    return [2]u64{ part1_solution, part1_solution + extra_screens_sum };
}

const OpType = enum {
    append,
    mul,
    div,
    replace,
    oct,
    bksp,
};
const Op = union(OpType) {
    append: u8,
    mul: u8,
    div: u8,
    replace: [2]u8,
    oct: void,
    bksp: void,
};

const Microwave = struct {
    screen: u64,
    buttons: std.ArrayList(Op),
    cache: [max_buttons][screen_max_value + 1]u64 = @splat(@splat(cache_miss)),

    pub fn push_button(self: *@This(), button_num: usize) !void {
        if (self.cache[button_num][self.screen] != cache_miss) {
            self.screen = self.cache[button_num][self.screen];
            return;
        }

        const curr_screen = self.screen;
        const next_screen = switch (self.buttons.items[button_num]) {
            .append => |digit| append(self.screen, digit),
            .mul => |digit| self.screen * digit,
            .div => |digit| self.screen / digit,
            .replace => |args| try replace(self.screen, args[0], args[1]),
            .oct => try octal(self.screen),
            .bksp => backspace(self.screen),
        };
        if (next_screen <= screen_max_value) {
            self.screen = next_screen;
        }

        self.cache[button_num][curr_screen] = self.screen;
    }

    pub fn deinit(self: *@This(), gpa: std.mem.Allocator) void {
        self.buttons.deinit(gpa);
    }
};

fn append(screen: u64, digit: u8) u64 {
    if (screen == 0) {
        return digit;
    }
    return screen * 10 + digit;
}

fn replace(screen: u64, from: u8, to: u8) !u64 {
    var buf: [screen_max_digits]u8 = undefined;
    const digits = try std.mem.print(&buf, "{d}", .{screen});
    std.mem.replaceScalar(u8, digits, from + '0', to + '0');
    return std.fmt.parseUnsigned(u64, digits, 10);
}

fn octal(screen: u64) !u64 {
    var buf: [screen_max_digits * 2]u8 = undefined;
    const digits = try std.mem.print(&buf, "{o}", .{screen});
    return std.fmt.parseUnsigned(u64, digits, 10);
}

fn backspace(screen: u64) u64 {
    if (screen == 0) {
        return 0;
    }
    return screen / 10;
}

pub fn main(init: std.process.Init) !void {
    var stdout_buffer: [1024]u8 = undefined;
    var stdout_writer = std.Io.File.stdout().writer(init.io, &stdout_buffer);
    var stdout = &stdout_writer.interface;

    var fba = std.heap.FixedBufferAllocator.init(&alloc_buf);
    const allocator = fba.allocator();

    var mv = try parseInput(puzzle_input, fba.allocator());
    defer mv.deinit(allocator);
    const part1_solution, const part2_solution = try solve(&mv, allocator);

    try stdout.print("Part 1: {d}\n", .{part1_solution});
    try stdout.print("Part 2: {d}\n", .{part2_solution});
    try stdout.flush();
}

fn parseInput(input: []const u8, gpa: std.mem.Allocator) !Microwave {
    var buttons = try std.ArrayList(Op).initCapacity(gpa, max_buttons);
    var iter = std.mem.tokenizeAny(u8, input, std.ascii.whitespace ++ "[]");
    while (iter.next()) |button| {
        const op: Op = switch (button[0]) {
            '0'...'9' => if (button.len == 1) Op{ .append = button[0] - '0' } else Op{ .replace = [2]u8{ button[0] - '0', button[3] - '0' } },
            '*' => Op{ .mul = button[1] - '0' },
            '/' => Op{ .div = button[1] - '0' },
            'o' => Op{ .oct = {} },
            'b' => Op{ .bksp = {} },
            else => unreachable, // assume input will never land here
        };
        buttons.appendAssumeCapacity(op);
    }

    return Microwave{
        .screen = 0,
        .buttons = buttons,
    };
}

test "part 1 test input" {
    const test_input = "[9] [*9] [/2] [1->9] [oct] [bksp]";
    const expected = 4268;

    var microwave = try parseInput(test_input, std.testing.allocator);
    defer microwave.deinit(std.testing.allocator);
    const got = (try solve(&microwave, std.testing.allocator))[0];

    try std.testing.expectEqual(expected, got);
}

test "part 2 test input" {
    const test_input = "[9] [*9] [/2] [1->9] [oct] [bksp]";
    const expected = 35332647;

    var microwave = try parseInput(test_input, std.testing.allocator);
    defer microwave.deinit(std.testing.allocator);
    const got = (try solve(&microwave, std.testing.allocator))[1];

    try std.testing.expectEqual(expected, got);
}

fn benchSolve(_: std.mem.Allocator) void {
    var fba = std.heap.FixedBufferAllocator.init(&alloc_buf);
    const allocator = fba.allocator();

    var mv = parseInput(puzzle_input, allocator) catch @panic("error parsing");
    std.mem.doNotOptimizeAway(solve(&mv, allocator) catch @panic("error solving"));
}

test "bench" {
    const zbench = @import("zbench");
    var bench = zbench.Benchmark.init(std.testing.allocator, .{});
    defer bench.deinit();

    try bench.add("solve part 1 and 2", benchSolve, .{});
    try bench.run(std.testing.io, .stdout());
}

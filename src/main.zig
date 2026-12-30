const std = @import("std");

const process = std.process;
const ascii = std.ascii;
const fmt = std.fmt;
const mem = std.mem;
const Io = std.Io;
const Dir = Io.Dir;
const File = Io.File;
const ArrayList = std.ArrayList(u8);
const MultiArrayList = std.MultiArrayList(ArrayList);

pub fn main(init: process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;
    var iterator: process.Args.Iterator = init.minimal.args.iterate();
    _ = iterator.skip();
    const filename: []const u8 = iterator.next() orelse process.fatal("No filename given.", .{});
    var absolute: bool = false;
    var file: File = undefined;
    const file_flags: Dir.OpenFileOptions =
        .{
            .allow_ctty = false,
            .allow_directory = false,
            .follow_symlinks = true,
            .lock = .none,
            .lock_nonblocking = false,
            .mode = .read_write,
            .path_only = false,
            .resolve_beneath = false,
        };
    if (filename[0] == '/') {
        absolute = true;
        file = Dir.openFileAbsolute(io, filename, file_flags) catch |err| blk: {
            if (err == Dir.OpenError.FileNotFound) {
                break :blk try Dir.createFileAbsolute(io, filename, .{ .read = true });
            } else {
                return err;
            }
        };
    } else {
        file = Dir.cwd().openFile(io, filename, file_flags) catch |err| blk: {
            if (err == Dir.OpenError.FileNotFound) {
                break :blk try Dir.cwd().createFile(io, filename, .{ .read = true });
            } else {
                return err;
            }
        };
    }
    var read_buffer: [512]u8 = undefined;
    var stdout_buffer: [512]u8 = undefined;
    var stdin_buffer: [512]u8 = undefined;
    var reader: File.Reader = file.reader(io, &read_buffer);
    var stdout_writer: File.Writer = File.stdout().writer(io, &stdout_buffer);
    var stdin_reader: File.Reader = File.stdin().reader(io, &stdin_buffer);

    var line: ArrayList = .empty;
    var text: MultiArrayList = .empty;

    while (true) {
        const char: u8 = reader.interface.takeByte() catch |err|
            {
                if (err != Io.Reader.Error.EndOfStream) {
                    return err;
                }
                break;
            };

        if (char == '\n') {
            const clone: ArrayList = try line.clone(gpa);
            line.clearAndFree(gpa);
            try text.append(gpa, clone);
        } else {
            try line.append(gpa, char);
        }
    }

    if (text.len == 0) {
        const empty_arr: ArrayList = try .initCapacity(gpa, 1);
        try text.append(gpa, empty_arr);
    }

    var slice: MultiArrayList.Slice = undefined;
    var items: []ArrayList.Slice = undefined;
    var text_line: ArrayList = undefined;
    var x: usize = 0;
    var y: usize = 0;

    while (true) {
        var char: u8 = try stdin_reader.interface.takeByte();
        line = .empty;
        slice = text.slice();
        items = slice.items(.items);
        text_line = text.get(y);

        switch (char) {
            'm' => {
                stdin_reader.interface.toss(1);
                while (char != ':') {
                    char = try stdin_reader.interface.takeByte();
                    if (!ascii.isDigit(char)) {
                        try stdout_writer.interface.print("Expected a number, found {c}", .{char});
                        break;
                    }
                    try line.append(gpa, char);
                }
                const tmp_y: usize = try fmt.parseInt(usize, line.items, 10);
                if (tmp_y >= text.len) {
                    try stdout_writer.file.writeStreamingAll(io, "Invalid y coordinate\n");
                    line.clearAndFree(gpa);
                    while (char != '\n') {
                        char = try stdin_reader.interface.takeByte();
                    }
                    continue;
                }
                y = tmp_y;
                line.clearAndFree(gpa);
                while (char != '\n') {
                    char = try stdin_reader.interface.takeByte();
                    if (!ascii.isDigit(char)) {
                        try stdout_writer.interface.print("Expected a number, found {c}", .{char});
                        break;
                    }
                    try line.append(gpa, char);
                }
                const tmp_x: usize = try fmt.parseInt(usize, line.items, 10);
                const tmp_line: ArrayList = text.get(y);
                if (tmp_x >= tmp_line.items.len) {
                    try stdout_writer.file.writeStreamingAll(io, "Invalid x coordinate\n");
                    line.clearAndFree(gpa);
                    continue;
                }
                x = tmp_x;
                line.clearAndFree(gpa);
            },

            'i' => {
                stdin_reader.interface.toss(1);
                char = try stdin_reader.interface.takeByte();
                while (char != '\n') {
                    try line.append(gpa, char);
                    char = try stdin_reader.interface.takeByte();
                }
                try text_line.ensureUnusedCapacity(gpa, line.items.len);
                try text_line.insertSlice(gpa, x, line.items);
                try text.insert(gpa, y, text_line);
                text.orderedRemove(y + 1);
                line.clearAndFree(gpa);
            },

            'd' => {
                _ = text_line.orderedRemove(x);
                try text.insert(gpa, y, text_line);
                text.orderedRemove(y + 1);
            },

            'n' => {
                const new_line: []u8 = try gpa.alloc(u8, text_line.items.len - x);
                @memcpy(new_line, text_line.items[x..]);
                text_line.shrinkRetainingCapacity(x);
                line = .fromOwnedSlice(new_line);
                const clone = try line.clone(gpa);
                try text.insert(gpa, y + 1, clone);
                try text.insert(gpa, y, text_line);
                text.orderedRemove(y + 1);
                line.clearAndFree(gpa);
                y += 1;
                x = 0;
            },

            'p' => {
                for (items, 0..) |item, i| {
                    if (i == y) {
                        const pre_cursor: []u8 = item[0..x];
                        const post_cursor: []u8 = item[x..];
                        try stdout_writer.interface.print("{s}!YOU ARE HERE!{s}\n", .{ pre_cursor, post_cursor });
                    } else {
                        try stdout_writer.interface.print("{s}\n", .{item});
                    }
                    try stdout_writer.interface.flush();
                }
            },
            'w' => {
                const tmp_name = try mem.concat(gpa, u8, &.{ filename, ".tmp" });
                defer gpa.free(tmp_name);
                var tmp_file: File = undefined;
                if (absolute) {
                    tmp_file = try Dir.createFileAbsolute(io, tmp_name, .{});
                } else {
                    tmp_file = try Dir.cwd().createFile(io, tmp_name, .{});
                }
                var tmp_buffer: [512]u8 = undefined;
                var tmp_writer: File.Writer = tmp_file.writer(io, &tmp_buffer);
                for (items) |item| {
                    try tmp_writer.interface.print("{s}\n", .{item});
                }
                try tmp_writer.flush();
                tmp_file.close(io);
                if (absolute) {
                    try Dir.copyFileAbsolute(tmp_name, filename, io, .{});
                    try Dir.deleteFileAbsolute(io, tmp_name);
                } else {
                    try Dir.copyFile(.cwd(), tmp_name, .cwd(), filename, io, .{});
                    try Dir.cwd().deleteFile(io, tmp_name);
                }
            },

            'q' => break,

            '\n' => continue,

            else => try stdout_writer.file.writeStreamingAll(io, "Command unrecognized\n"),
        }
    }

    for (0..text.len) |i| {
        var i_line = text.get(i);
        i_line.deinit(gpa);
    }
    text.deinit(gpa);
}

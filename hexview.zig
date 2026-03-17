const std = @import("std");

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    const args = try std.process.argsAlloc(allocator);
    defer std.process.argsFree(allocator, args);

    if (args.len < 2) {
        printUsage();
        return;
    }

    // Parse arguments
    var file_path: ?[]const u8 = null;
    var start_offset: u64 = 0;
    var length: ?u64 = null;
    var bytes_per_line: usize = 16;
    var show_ascii = true;
    var highlight_nonzero = false;

    var i: usize = 1;
    while (i < args.len) : (i += 1) {
        const arg = args[i];

        if (std.mem.eql(u8, arg, "-h") or std.mem.eql(u8, arg, "--help")) {
            printUsage();
            return;
        } else if (std.mem.eql(u8, arg, "-s") or std.mem.eql(u8, arg, "--start")) {
            if (i + 1 < args.len) {
                i += 1;
                start_offset = parseOffset(args[i]) catch 0;
            }
        } else if (std.mem.eql(u8, arg, "-n") or std.mem.eql(u8, arg, "--length")) {
            if (i + 1 < args.len) {
                i += 1;
                length = std.fmt.parseInt(u64, args[i], 10) catch null;
            }
        } else if (std.mem.eql(u8, arg, "-w") or std.mem.eql(u8, arg, "--width")) {
            if (i + 1 < args.len) {
                i += 1;
                bytes_per_line = std.fmt.parseInt(usize, args[i], 10) catch 16;
                if (bytes_per_line == 0) bytes_per_line = 16;
                if (bytes_per_line > 64) bytes_per_line = 64;
            }
        } else if (std.mem.eql(u8, arg, "--no-ascii")) {
            show_ascii = false;
        } else if (std.mem.eql(u8, arg, "--highlight") or std.mem.eql(u8, arg, "-H")) {
            highlight_nonzero = true;
        } else if (file_path == null) {
            file_path = arg;
        }
    }

    if (file_path == null) {
        printUsage();
        return;
    }

    try hexDump(file_path.?, start_offset, length, bytes_per_line, show_ascii, highlight_nonzero);
}

fn printUsage() void {
    const usage =
        \\hexview - Binary Hex Viewer
        \\
        \\Usage: hexview <file> [options]
        \\
        \\Options:
        \\  -s, --start OFFSET   Start at offset (hex: 0x100 or decimal: 256)
        \\  -n, --length N       Number of bytes to display
        \\  -w, --width N        Bytes per line (default: 16, max: 64)
        \\  --no-ascii           Hide ASCII column
        \\  -H, --highlight      Highlight non-zero and printable bytes
        \\  -h, --help           Show this help
        \\
        \\Examples:
        \\  hexview file.exe                    View from start
        \\  hexview file.exe -s 0x100           Start at offset 0x100
        \\  hexview file.exe -s 0x100 -n 256    Show 256 bytes from 0x100
        \\  hexview file.exe -w 32              32 bytes per line
        \\  hexview file.exe -H                 Highlight interesting bytes
        \\
        \\Output Format:
        \\  OFFSET   | HEX BYTES                                        | ASCII
        \\  00000000 | 4d 5a 90 00 03 00 00 00 04 00 00 00 ff ff 00 00 | MZ..............
        \\
    ;
    std.debug.print("{s}", .{usage});
}

fn parseOffset(s: []const u8) !u64 {
    // Handle hex prefix
    if (s.len > 2 and s[0] == '0' and (s[1] == 'x' or s[1] == 'X')) {
        return std.fmt.parseInt(u64, s[2..], 16);
    }
    // Try decimal
    return std.fmt.parseInt(u64, s, 10);
}

fn hexDump(file_path: []const u8, start_offset: u64, length: ?u64, bytes_per_line: usize, show_ascii: bool, highlight: bool) !void {
    const file = std.fs.cwd().openFile(file_path, .{}) catch |err| {
        std.debug.print("Error opening file: {}\n", .{err});
        return;
    };
    defer file.close();

    const stat = try file.stat();
    const file_size = stat.size;

    if (start_offset >= file_size) {
        std.debug.print("Error: Start offset 0x{x} exceeds file size ({d} bytes)\n", .{ start_offset, file_size });
        return;
    }

    // Seek to start offset
    try file.seekTo(start_offset);

    // Calculate how many bytes to read
    const remaining = file_size - start_offset;
    const bytes_to_read = if (length) |l| @min(l, remaining) else remaining;

    // Print header
    std.debug.print("\n", .{});
    std.debug.print("File:   {s}\n", .{file_path});
    std.debug.print("Size:   {d} bytes (0x{x})\n", .{ file_size, file_size });
    std.debug.print("Offset: 0x{x:0>8} - 0x{x:0>8} ({d} bytes)\n", .{ start_offset, start_offset + bytes_to_read, bytes_to_read });
    std.debug.print("\n", .{});

    // Print column header
    printColumnHeader(bytes_per_line, show_ascii);

    // Read and display in chunks
    const chunk_size: usize = 4096;
    var buffer: [4096]u8 = undefined;
    var current_offset = start_offset;
    var bytes_remaining = bytes_to_read;

    while (bytes_remaining > 0) {
        const to_read = @min(chunk_size, bytes_remaining);
        const bytes_read = try file.read(buffer[0..to_read]);

        if (bytes_read == 0) break;

        // Process each line
        var line_offset: usize = 0;
        while (line_offset < bytes_read) {
            const line_end = @min(line_offset + bytes_per_line, bytes_read);
            const line_data = buffer[line_offset..line_end];

            printHexLine(current_offset + line_offset, line_data, bytes_per_line, show_ascii, highlight);

            line_offset += bytes_per_line;
        }

        current_offset += bytes_read;
        bytes_remaining -= bytes_read;
    }

    std.debug.print("\n", .{});
}

fn printColumnHeader(bytes_per_line: usize, show_ascii: bool) void {
    // Offset column
    std.debug.print("          ", .{});

    // Hex column headers
    var col: usize = 0;
    while (col < bytes_per_line) : (col += 1) {
        if (col > 0 and col % 8 == 0) {
            std.debug.print(" ", .{});
        }
        std.debug.print("{x:0>2} ", .{col});
    }

    if (show_ascii) {
        std.debug.print("| ", .{});
        col = 0;
        while (col < bytes_per_line) : (col += 1) {
            std.debug.print("{x}", .{col % 16});
        }
    }

    std.debug.print("\n", .{});

    // Separator line
    std.debug.print("----------", .{});
    col = 0;
    while (col < bytes_per_line) : (col += 1) {
        if (col > 0 and col % 8 == 0) {
            std.debug.print("-", .{});
        }
        std.debug.print("---", .{});
    }

    if (show_ascii) {
        std.debug.print("-+-", .{});
        col = 0;
        while (col < bytes_per_line) : (col += 1) {
            std.debug.print("-", .{});
        }
    }

    std.debug.print("\n", .{});
}

fn printHexLine(offset: u64, data: []const u8, bytes_per_line: usize, show_ascii: bool, highlight: bool) void {
    // Print offset
    std.debug.print("{x:0>8}  ", .{offset});

    // Print hex bytes
    for (data, 0..) |byte, idx| {
        if (idx > 0 and idx % 8 == 0) {
            std.debug.print(" ", .{});
        }

        if (highlight) {
            if (byte == 0x00) {
                // Null bytes - dim
                std.debug.print(".. ", .{});
            } else if (isPrintable(byte)) {
                // Printable ASCII - show normally
                std.debug.print("{x:0>2} ", .{byte});
            } else {
                // Non-printable non-zero - interesting
                std.debug.print("{x:0>2} ", .{byte});
            }
        } else {
            std.debug.print("{x:0>2} ", .{byte});
        }
    }

    // Pad if line is shorter than full width
    if (data.len < bytes_per_line) {
        var pad = data.len;
        while (pad < bytes_per_line) : (pad += 1) {
            if (pad > 0 and pad % 8 == 0) {
                std.debug.print(" ", .{});
            }
            std.debug.print("   ", .{});
        }
    }

    // Print ASCII column
    if (show_ascii) {
        std.debug.print("| ", .{});

        for (data) |byte| {
            if (isPrintable(byte)) {
                std.debug.print("{c}", .{byte});
            } else {
                std.debug.print(".", .{});
            }
        }

        // Pad ASCII column
        if (data.len < bytes_per_line) {
            var pad = data.len;
            while (pad < bytes_per_line) : (pad += 1) {
                std.debug.print(" ", .{});
            }
        }
    }

    std.debug.print("\n", .{});
}

fn isPrintable(c: u8) bool {
    return c >= 0x20 and c <= 0x7E;
}

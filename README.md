# Day Seven: Hex Viewer

A Zig-based binary hex viewer for inspecting files byte-by-byte. Essential for reverse engineering, malware analysis, and binary forensics.

## Features

- **Classic Hex Dump Format**: Offset | Hex Bytes | ASCII representation
- **Offset Navigation**: Jump to any position in the file (hex or decimal)
- **Configurable Width**: Display 8, 16, 32, or up to 64 bytes per line
- **Large File Support**: Streams data efficiently for any file size
- **Highlight Mode**: Visually distinguish null bytes from data

## Build

```bash
# Standard build
zig build-exe hexview.zig -O ReleaseSmall

# Optimized Windows build
zig build-exe hexview.zig -target x86_64-windows-gnu -O ReleaseSmall -fstrip -femit-bin="hexview.exe"
```

## Usage

```bash
# View file from beginning
hexview file.exe

# Start at hex offset 0x100
hexview file.exe -s 0x100

# Show 256 bytes starting at offset 512
hexview file.exe -s 512 -n 256

# Wide view (32 bytes per line)
hexview file.exe -w 32

# Highlight mode (dims null bytes)
hexview file.exe -H

# Compact view without ASCII
hexview file.exe --no-ascii
```

## Options

| Option | Description |
|--------|-------------|
| `-s, --start OFFSET` | Start at offset (hex: 0x100 or decimal: 256) |
| `-n, --length N` | Number of bytes to display |
| `-w, --width N` | Bytes per line (default: 16, max: 64) |
| `--no-ascii` | Hide ASCII column |
| `-H, --highlight` | Null bytes shown as `..` |
| `-h, --help` | Show help |

## Example Output

```
File:   notepad.exe
Size:   360448 bytes (0x58000)
Offset: 0x00000000 - 0x00000100 (256 bytes)

          00 01 02 03 04 05 06 07  08 09 0a 0b 0c 0d 0e 0f | 0123456789abcdef
--------------------------------------------------------------------------+------------------
00000000  4d 5a 90 00 03 00 00 00  04 00 00 00 ff ff 00 00 | MZ..............
00000010  b8 00 00 00 00 00 00 00  40 00 00 00 00 00 00 00 | ........@.......
00000020  00 00 00 00 00 00 00 00  00 00 00 00 00 00 00 00 | ................
00000030  00 00 00 00 00 00 00 00  00 00 00 00 f0 00 00 00 | ................
00000040  0e 1f ba 0e 00 b4 09 cd  21 b8 01 4c cd 21 54 68 | ........!..L.!Th
00000050  69 73 20 70 72 6f 67 72  61 6d 20 63 61 6e 6e 6f | is program canno
00000060  74 20 62 65 20 72 75 6e  20 69 6e 20 44 4f 53 20 | t be run in DOS 
00000070  6d 6f 64 65 2e 0d 0d 0a  24 00 00 00 00 00 00 00 | mode....$.......
```

## Reading the Output

| Column | Description |
|--------|-------------|
| **Offset** | File position in hexadecimal |
| **Hex Bytes** | 16 bytes displayed as hex, grouped by 8 |
| **ASCII** | Printable characters (0x20-0x7E), dots for others |

## Common Analysis Tasks

### Find PE Header
```bash
hexview file.exe -n 256
# Look for "MZ" at 0x00, "PE" signature offset at 0x3C
```

### Examine PE Signature
```bash
# After finding PE offset (e.g., 0xF0 from 0x3C)
hexview file.exe -s 0xF0 -n 128
```

### Check for Embedded Files
```bash
# Search for magic bytes deep in file
hexview file.exe -s 0x10000 -n 512
```

### Wide View for Patterns
```bash
# See more data per line to spot patterns
hexview file.exe -w 32
```

## Integration with Day Tools

```bash
# Day 3: Find strings, then hex view around them
zbinstr suspicious.exe
hexview suspicious.exe -s 0x1234 -n 128

# Day 4: Get PE info, then examine specific sections
peparse suspicious.exe
hexview suspicious.exe -s 0x400 -n 256

# Day 5: Check entropy, then view high-entropy sections
entropy suspicious.exe
hexview suspicious.exe -s 0x1000 -n 512

# Day 6: Find pattern, then view context
patternscan suspicious.exe "4D 5A"
hexview suspicious.exe -s 0x0 -n 128
```

## Related Tools

| Tool | Description |
|------|-------------|
| **Day Three** | Binary String Extractor |
| **Day Four** | PE Parser |
| **Day Five** | Entropy Calculator |
| **Day Six** | Pattern Scanner |
| **HxD** | GUI hex editor |
| **xxd** | Unix hex dump |

## License

MIT License - See LICENSE file

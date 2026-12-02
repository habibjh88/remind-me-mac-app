// Sets a custom Finder icon on a file. Usage: swift scripts/SetFileIcon.swift <icon.icns> <file>
import AppKit

let args = CommandLine.arguments
guard args.count == 3, let icon = NSImage(contentsOfFile: args[1]) else {
    FileHandle.standardError.write("Usage: SetFileIcon.swift <icon.icns> <file>\n".data(using: .utf8)!)
    exit(1)
}
guard NSWorkspace.shared.setIcon(icon, forFile: args[2], options: []) else {
    FileHandle.standardError.write("Could not set icon\n".data(using: .utf8)!)
    exit(1)
}

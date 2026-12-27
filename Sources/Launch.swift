import AppKit

@main
struct Launch {
    @MainActor static func main() {
        let args = CommandLine.arguments
        if args.dropFirst().first == "--codex-stop" {
            CodexStop.send()
            return
        }
        if args.dropFirst().first == "--codex-hook" {
            guard args.count == 3, ["install", "remove"].contains(args[2]),
                  let path = Bundle.main.executableURL?.standardizedFileURL.path else { exit(64) }
            do {
                try CodexHook.configure(install: args[2] == "install", executable: path)
                print(args[2] == "install" ? "Codex Stop registered. Review it in /hooks." : "Glint Island Stop removed.")
            } catch {
                FileHandle.standardError.write(Data("Could not update hooks.json. Check permissions and JSON.\n".utf8))
                exit(1)
            }
            return
        }
        let app = NSApplication.shared
        let delegate = Application()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}

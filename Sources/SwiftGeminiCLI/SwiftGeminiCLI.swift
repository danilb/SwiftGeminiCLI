import Foundation

/// Defines log levels for the SwiftGeminiCLI output
public enum SwiftGeminiCLILogLevel {
    case debug
    case info
    case warning
    case error
}

/// Wraps the external `gemini` CLI tool for text analysis
public class SwiftGeminiCLI {
    
    /// Set working directory to the project folder for Gemini config access. If nil, defaults to current directory.
    public var projectFolderPath: String?
    
    public let geminiBinaryPath: String
    
    /// Optional closure to intercept logs.
    public var logger: ((String, SwiftGeminiCLILogLevel) -> Void)?
    
    // Model configuration
    public static let knownModels = [
        "gemini-2.5-flash",
        "gemini-2.5-pro",
        "gemini-2.0-flash",
        "gemini-1.5-pro",
        "gemini-1.5-flash"
    ]
    
    public var currentModel: String = "gemini-2.5-flash"
    
    public init(geminiBinaryPath: String = "") {
        // Try to find the real gemini CLI
        // Prefer the NVM/Node version which is the actual Gemini CLI
        let realGeminiPath = "/Users/danil/.nvm/versions/node/v23.8.0/bin/gemini"
        let defaultPath = "/usr/local/bin/gemini"
        let localPath = "\(NSHomeDirectory())/.local/bin/gemini"
        
        // Check if custom path provided
        if !geminiBinaryPath.isEmpty && FileManager.default.fileExists(atPath: geminiBinaryPath) {
            self.geminiBinaryPath = geminiBinaryPath
        } else if FileManager.default.fileExists(atPath: realGeminiPath) {
            // Prefer real gemini CLI over mock
            self.geminiBinaryPath = realGeminiPath
        } else if FileManager.default.fileExists(atPath: defaultPath) {
            self.geminiBinaryPath = defaultPath
        } else if FileManager.default.fileExists(atPath: localPath) {
            self.geminiBinaryPath = localPath
        } else {
            // Fallback: try to find via 'which' command
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/which")
            process.arguments = ["gemini"]
            let pipe = Pipe()
            process.standardOutput = pipe
            do {
                try process.run()
                process.waitUntilExit()
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                if let path = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines), 
                   !path.isEmpty {
                    self.geminiBinaryPath = path
                    return
                }
            } catch { }
            // Final fallback
            self.geminiBinaryPath = defaultPath
        }
    }
    
    private func log(_ message: String, level: SwiftGeminiCLILogLevel = .debug) {
        logger?(message, level)
    }
    
    /// Analyze an image using the gemini CLI tool
    /// - Parameters:
    ///   - imagePath: The file path to the image
    ///   - prompt: The text prompt to accompany the image
    /// - Returns: The analysis result from gemini
    public func analyzeImage(imagePath: String, prompt: String) async -> String? {
        // Use the @ syntax to reference the image file
        let fullPrompt = "\(prompt) @\(imagePath)"
        return await executeGeminiRequest(prompt: fullPrompt)
    }

    /// Send raw text as the prompt to gemini CLI (no wrapping)
    /// - Parameter text: The raw prompt to send
    /// - Returns: The response from gemini
    public func promptRaw(_ text: String) async -> String? {
        return await executeGeminiRequest(prompt: text)
    }
    
    // Track the active process for cancellation
    private var activeProcess: Process?
    private let processLock = NSLock()
    
    /// Cancel the currently running gemini process if any
    public func cancelActiveProcess() {
        processLock.lock()
        defer { processLock.unlock() }
        
        if let process = activeProcess, process.isRunning {
            log("[CLI] Terminating active gemini process...", level: .info)
            process.terminate()
        }
        activeProcess = nil
    }

    /// Execute gemini CLI with the currently selected model
    /// - Parameter prompt: The prompt to send to gemini
    /// - Returns: The response from gemini, or nil if fails
    private func executeGeminiRequest(prompt: String) async -> String? {
        let model = currentModel
        
        log("[CLI] 🤖 using model: \(model)", level: .info)
        
        if let result = await executeGemini(prompt: prompt, model: model) {
            return result
        } else {
            log("[CLI] ⚠️ Model \(model) failed", level: .error)
            return nil
        }
    }
    
    /// Execute gemini CLI with a given prompt and model
    /// - Parameters:
    ///   - prompt: The prompt to send to gemini
    ///   - model: The model to use (e.g., "gemini-2.0-flash-exp")
    /// - Returns: The response from gemini, or nil if execution fails
    private func executeGemini(prompt: String, model: String) async -> String? {
        // Create the process
        let process = Process()
        
        processLock.lock()
        self.activeProcess = process
        processLock.unlock()
        
        defer {
            processLock.lock()
            self.activeProcess = nil
            processLock.unlock()
        }
        
        process.executableURL = URL(fileURLWithPath: geminiBinaryPath)
        
        if let projectFolderPath = projectFolderPath {
            process.currentDirectoryURL = URL(fileURLWithPath: projectFolderPath)
        }
        
        // Use stdin for input, add model flag
        process.arguments = ["--model", model] 
        
        let inputPipe = Pipe()
        process.standardInput = inputPipe
        
        // Set up output pipe to capture stdout
        let outputPipe = Pipe()
        process.standardOutput = outputPipe
        
        // Set up error pipe to capture stderr
        let errorPipe = Pipe()
        process.standardError = errorPipe
        
        // Set environment
        var env = ProcessInfo.processInfo.environment
        env["HOME"] = NSHomeDirectory()
        process.environment = env
        
        // Debug: show the command we are about to run
        log("[CLI] Running gemini from \(geminiBinaryPath) via stdin", level: .debug)
        
        do {
            try process.run()
            
            // Write prompt to stdin and close it
            if let data = prompt.data(using: .utf8) {
                inputPipe.fileHandleForWriting.write(data)
                inputPipe.fileHandleForWriting.closeFile()
            }
            
            process.waitUntilExit()
            
            // Read the output
            let outputData = outputPipe.fileHandleForReading.readDataToEndOfFile()
            let fullOutput = String(data: outputData, encoding: .utf8) ?? ""
            
            // Filter out debug logs and unwanted lines
            let cleanOutput = fullOutput.components(separatedBy: .newlines)
                .filter { line in
                    !line.hasPrefix("[DEBUG]") &&
                    !line.hasPrefix("[STARTUP]") &&
                    !line.hasPrefix("Experiments loaded") &&
                    !line.hasPrefix("Session ID:") &&
                    !line.contains("experimentIds:") &&
                    !line.contains("flagId:") &&
                    !line.contains("floatValue:") &&
                    !line.contains("stringValue:") &&
                    !line.contains("boolValue:")
                }
                .joined(separator: "\n")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            
            let errorOutput = String(data: errorPipe.fileHandleForReading.readDataToEndOfFile(),
                                     encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            
            // Check for quota exhaustion error
            if let errorOutput = errorOutput, 
               (errorOutput.contains("exhausted your capacity") || errorOutput.contains("quota will reset")) {
                log("[CLI] ⚠️ API quota exhausted for model \(model): \(errorOutput)", level: .warning)
                return nil // Trigger fallback
            }
            
            if process.terminationStatus == 0 {
                // Return cleaned output
                return cleanOutput.isEmpty ? nil : cleanOutput
            } else {
                let errorMsg = "gemini command failed with status \(process.terminationStatus): \(errorOutput ?? "unknown error")"
                log("[CLI] \(errorMsg)", level: .error)
                return nil
            }
        } catch {
            let errorMsg = "Failed to execute gemini: \(error.localizedDescription)"
            log("[CLI] \(errorMsg)", level: .error)
            return nil
        }
    }
    
    /// Validate that the gemini binary exists and is accessible
    public func validateGeminiBinary() -> Bool {
        let fileManager = FileManager.default
        return fileManager.fileExists(atPath: geminiBinaryPath) && fileManager.isExecutableFile(atPath: geminiBinaryPath)
    }
    
    /// Validate that the project folder exists
    public func validateProjectFolder() -> Bool {
        guard let projectFolderPath = projectFolderPath else { return false }
        let fileManager = FileManager.default
        return fileManager.fileExists(atPath: projectFolderPath)
    }
}

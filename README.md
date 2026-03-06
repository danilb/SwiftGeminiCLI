# SwiftGeminiCLI

SwiftGeminiCLI is a lightweight Swift Package that wraps the external `gemini` command-line tool, enabling you to seamlessly interact with Google's Gemini models from your native Swift applications.

It provides a decoupled architecture with customizable logging and the ability to define the project's working directory.

## Features

- **Text prompting:** Send raw text queries directly to the `gemini` CLI.
- **Image analysis:** Easily pass image files along with prompts for Vision/OCR tasks. 
- **Decoupled Logging:** Inject your own logger logic via a closure instead of relying on hardcoded `print` statements.
- **Model Switching:** Quickly define which underlying Gemini model to use (e.g., `gemini-2.5-flash`, `gemini-1.5-pro`).
- **Process Cancellation:** Thread-safe capability to easily stop an active, long-running Gemini text analysis process.

## Requirements

- **Swift 5.9+**
- **macOS 13+**
- The external `gemini` CLI tool installed and accessible in your environment (`/usr/local/bin/gemini`, Node version, etc.).

## Installation

Add this package to your `Package.swift` file:

```swift
dependencies: [
    .package(url: "https://github.com/danilb/SwiftGeminiCLI.git", from: "1.0.0")
]
```

## Basic Usage

```swift
import SwiftGeminiCLI

let cli = SwiftGeminiCLI()

// Set root path if the tool needs a specific executing directory
cli.projectFolderPath = "/path/to/project"

// Define the model
cli.currentModel = "gemini-2.5-flash"

// Custom logging wrapper to print directly
cli.logger = { message, level in
    print("[\(level)] \(message)")
}

// Ensure the CLI tool is actually available
if cli.validateGeminiBinary() {
    print("Gemini CLI is ready.")
}

Task {
    // Basic text prompt
    let response = await cli.promptRaw("What is the capital of France?")
    print(response ?? "No response")
    
    // Image analysis
    let imageAnalysis = await cli.analyzeImage(imagePath: "/path/to/image.png", prompt: "What is in this image?")
    print(imageAnalysis ?? "No response")
}
```

## License

This library is essentially a tiny native wrapper layer around the external execution of `gemini` CLI. Use and distribute under your preferred Open Source License within this repository's bounds.

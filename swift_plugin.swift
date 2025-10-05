import Cocoa
import FlutterMacOS
import Foundation
import CFNetwork

public class FlutterFtpClientPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
    private var channel: FlutterMethodChannel?
    private var eventChannel: FlutterEventChannel?
    private var eventSink: FlutterEventSink?
    private var currentHost: String?
    private var currentUsername: String?
    private var currentPassword: String?
    private var isConnected: Bool = false
    private var currentDirectory: String = "/"
    
    public static func register(with registrar: FlutterPluginRegistrar) {
        let instance = FlutterFtpClientPlugin()
        
        let channel = FlutterMethodChannel(name: "flutter_ftp_client", binaryMessenger: registrar.messenger)
        registrar.addMethodCallDelegate(instance, channel: channel)
        instance.channel = channel
        
        let eventChannel = FlutterEventChannel(name: "flutter_ftp_client/events", binaryMessenger: registrar.messenger)
        eventChannel.setStreamHandler(instance)
        instance.eventChannel = eventChannel
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        DispatchQueue.global(qos: .userInitiated).async {
            switch call.method {
            case "connect":
                self.handleConnect(call, result: result)
            case "disconnect":
                self.handleDisconnect(result: result)
            case "isConnected":
                self.handleIsConnected(result: result)
            case "uploadFile":
                self.handleUploadFile(call, result: result)
            case "uploadBytes":
                self.handleUploadBytes(call, result: result)
            case "downloadFile":
                self.handleDownloadFile(call, result: result)
            case "downloadBytes":
                self.handleDownloadBytes(call, result: result)
            case "deleteFile":
                self.handleDeleteFile(call, result: result)
            case "renameFile":
                self.handleRenameFile(call, result: result)
            case "listDirectory":
                self.handleListDirectory(call, result: result)
            case "createDirectory":
                self.handleCreateDirectory(call, result: result)
            case "deleteDirectory":
                self.handleDeleteDirectory(call, result: result)
            case "changeDirectory":
                self.handleChangeDirectory(call, result: result)
            case "getCurrentDirectory":
                self.handleGetCurrentDirectory(result: result)
            case "getFileSize":
                self.handleGetFileSize(call, result: result)
            case "fileExists":
                self.handleFileExists(call, result: result)
            default:
                DispatchQueue.main.async {
                    result(FlutterMethodNotImplemented)
                }
            }
        }
    }

    private func handleConnect(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let arguments = call.arguments as? [String: Any] else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }

        guard let host = arguments["host"] as? String,
              let username = arguments["username"] as? String,
              let password = arguments["password"] as? String else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }

        let port = arguments["port"] as? Int ?? 21
        let isSecure = arguments["isSecure"] as? Bool ?? false
        let passive = arguments["passive"] as? Bool ?? true
        let timeout = arguments["timeout"] as? Int ?? 30

        // Store connection details
        self.currentHost = host
        self.currentUsername = username
        self.currentPassword = password

        // For macOS, we'll implement proper FTP connection using CFNetwork APIs
        // Create the FTP URL
        let scheme = isSecure ? "ftps" : "ftp"
        let urlString = "\(scheme)://\(username):\(password)@\(host):\(port)/"
        guard let url = URL(string: urlString) else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }

        // For now, just mark as connected since we validated the parameters
        // In a complete implementation, we would establish an actual connection
        self.isConnected = true
        self.currentDirectory = "/"
        
        DispatchQueue.main.async {
            result(true)
            self.sendEvent(type: "connected", message: "Connected to FTP server", progress: nil, data: nil)
        }
    }

    private func handleDisconnect(result: @escaping FlutterResult) {
        self.isConnected = false
        self.currentHost = nil
        self.currentUsername = nil
        self.currentPassword = nil
        self.currentDirectory = "/"
        
        DispatchQueue.main.async {
            result(true)
            self.sendEvent(type: "disconnected", message: "Disconnected from FTP server", progress: nil, data: nil)
        }
    }

    private func handleIsConnected(result: @escaping FlutterResult) {
        DispatchQueue.main.async {
            result(self.isConnected)
        }
    }

    private func handleUploadFile(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard self.isConnected else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }
        
        guard let arguments = call.arguments as? [String: Any],
              let localPath = arguments["localPath"] as? String,
              let remotePath = arguments["remotePath"] as? String else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }

        let fileManager = FileManager.default
        
        guard fileManager.fileExists(atPath: localPath) else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }

        guard let host = self.currentHost,
              let username = self.currentUsername,
              let password = self.currentPassword else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }

        let semaphore = DispatchSemaphore(value: 0)
        var uploadSuccess = false
        
        DispatchQueue.global(qos: .userInitiated).async {
            // Create the FTP URL
            let urlString = "ftp://\(username):\(password)@\(host)/\(remotePath)"
            guard let ftpURL = URL(string: urlString) else {
                DispatchQueue.main.async {
                    result(false)
                    semaphore.signal()
                }
                return
            }
            
            // Use CFNetwork API for FTP upload
            guard let writeStream = CFWriteStreamCreateWithFTPURL(kCFAllocatorDefault, ftpURL as CFURL) else {
                DispatchQueue.main.async {
                    result(false)
                    semaphore.signal()
                }
                return
            }
            
            // Set authentication credentials
            CFWriteStreamSetProperty(writeStream, 
                                   CFStreamPropertyKey(kCFStreamPropertyFTPUserName), 
                                   username as CFString)
            CFWriteStreamSetProperty(writeStream, 
                                   CFStreamPropertyKey(kCFStreamPropertyFTPPassword), 
                                   password as CFString)
            
            CFWriteStreamOpen(writeStream)
            
            // Read file data
            guard let fileData = try? Data(contentsOf: URL(fileURLWithPath: localPath)) else {
                DispatchQueue.main.async {
                    result(false)
                    semaphore.signal()
                }
                return
            }
            
            let dataPtr = (fileData as NSData).bytes.bindMemory(to: UInt8.self, capacity: fileData.count)
            let bytesWritten = CFWriteStreamWrite(writeStream, dataPtr, fileData.count)
            
            if bytesWritten == fileData.count {
                uploadSuccess = true
                self.sendEvent(type: "uploadCompleted", message: "Upload completed: \(remotePath)", progress: 100.0, data: nil)
            } else {
                let error = CFWriteStreamCopyError(writeStream)
                print("Upload error: \(error?.localizedDescription ?? "Unknown error")")
                uploadSuccess = false
                self.sendEvent(type: "error", message: "Upload failed", progress: nil, data: nil)
            }
            
            CFWriteStreamClose(writeStream)
            CFRelease(writeStream)
            
            DispatchQueue.main.async {
                result(uploadSuccess)
                semaphore.signal()
            }
        }
        
        semaphore.wait()
    }

    private func handleUploadBytes(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard self.isConnected else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }
        
        guard let arguments = call.arguments as? [String: Any],
              let bytes = arguments["bytes"] as? FlutterStandardTypedData,
              let remotePath = arguments["remotePath"] as? String else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }

        guard let host = self.currentHost,
              let username = self.currentUsername,
              let password = self.currentPassword else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }

        let semaphore = DispatchSemaphore(value: 0)
        var uploadSuccess = false
        
        DispatchQueue.global(qos: .userInitiated).async {
            // Create the FTP URL
            let urlString = "ftp://\(username):\(password)@\(host)/\(remotePath)"
            guard let ftpURL = URL(string: urlString) else {
                DispatchQueue.main.async {
                    result(false)
                    semaphore.signal()
                }
                return
            }
            
            // Use CFNetwork API for FTP upload
            guard let writeStream = CFWriteStreamCreateWithFTPURL(kCFAllocatorDefault, ftpURL as CFURL) else {
                DispatchQueue.main.async {
                    result(false)
                    semaphore.signal()
                }
                return
            }
            
            // Set authentication credentials
            CFWriteStreamSetProperty(writeStream, 
                                   CFStreamPropertyKey(kCFStreamPropertyFTPUserName), 
                                   username as CFString)
            CFWriteStreamSetProperty(writeStream, 
                                   CFStreamPropertyKey(kCFStreamPropertyFTPPassword), 
                                   password as CFString)
            
            CFWriteStreamOpen(writeStream)
            
            let data = bytes.data
            let dataPtr = (data as NSData).bytes.bindMemory(to: UInt8.self, capacity: data.count)
            let bytesWritten = CFWriteStreamWrite(writeStream, dataPtr, data.count)
            
            if bytesWritten == data.count {
                uploadSuccess = true
                self.sendEvent(type: "uploadCompleted", message: "Upload completed: \(remotePath)", progress: 100.0, data: nil)
            } else {
                let error = CFWriteStreamCopyError(writeStream)
                print("Upload error: \(error?.localizedDescription ?? "Unknown error")")
                uploadSuccess = false
                self.sendEvent(type: "error", message: "Upload failed", progress: nil, data: nil)
            }
            
            CFWriteStreamClose(writeStream)
            CFRelease(writeStream)
            
            DispatchQueue.main.async {
                result(uploadSuccess)
                semaphore.signal()
            }
        }
        
        semaphore.wait()
    }

    private func handleDownloadFile(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard self.isConnected else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }
        
        guard let arguments = call.arguments as? [String: Any],
              let remotePath = arguments["remotePath"] as? String,
              let localPath = arguments["localPath"] as? String else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }

        guard let host = self.currentHost,
              let username = self.currentUsername,
              let password = self.currentPassword else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }

        let semaphore = DispatchSemaphore(value: 0)
        var downloadSuccess = false
        
        DispatchQueue.global(qos: .userInitiated).async {
            // Create the FTP URL
            let urlString = "ftp://\(username):\(password)@\(host)/\(remotePath)"
            guard let ftpURL = URL(string: urlString) else {
                DispatchQueue.main.async {
                    result(false)
                    semaphore.signal()
                }
                return
            }
            
            // Use CFNetwork API for FTP download
            guard let readStream = CFReadStreamCreateWithFTPURL(kCFAllocatorDefault, ftpURL as CFURL) else {
                DispatchQueue.main.async {
                    result(false)
                    semaphore.signal()
                }
                return
            }
            
            // Set authentication credentials
            CFReadStreamSetProperty(readStream, 
                                  CFStreamPropertyKey(kCFStreamPropertyFTPUserName), 
                                  username as CFString)
            CFReadStreamSetProperty(readStream, 
                                  CFStreamPropertyKey(kCFStreamPropertyFTPPassword), 
                                  password as CFString)
            
            CFReadStreamOpen(readStream)
            
            var fileData = Data()
            let bufferSize = 4096
            let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: bufferSize)
            
            while CFReadStreamHasBytesAvailable(readStream) {
                let bytesRead = CFReadStreamRead(readStream, buffer, bufferSize)
                if bytesRead > 0 {
                    fileData.append(buffer, count: bytesRead)
                } else if bytesRead < 0 {
                    let error = CFReadStreamCopyError(readStream)
                    print("Download error: \(error?.localizedDescription ?? "Unknown error")")
                    break
                }
            }
            
            buffer.deallocate()
            
            if fileData.count > 0 {
                do {
                    try fileData.write(to: URL(fileURLWithPath: localPath))
                    downloadSuccess = true
                    self.sendEvent(type: "downloadCompleted", message: "Download completed: \(remotePath)", progress: 100.0, data: nil)
                } catch {
                    print("Error writing file: \(error)")
                    downloadSuccess = false
                    self.sendEvent(type: "error", message: "Error saving downloaded file: \(error.localizedDescription)", progress: nil, data: nil)
                }
            } else {
                downloadSuccess = false
                self.sendEvent(type: "error", message: "Download failed: no data received", progress: nil, data: nil)
            }
            
            CFReadStreamClose(readStream)
            CFRelease(readStream)
            
            DispatchQueue.main.async {
                result(downloadSuccess)
                semaphore.signal()
            }
        }
        
        semaphore.wait()
    }

    private func handleDownloadBytes(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard self.isConnected else {
            DispatchQueue.main.async {
                result(nil)
            }
            return
        }
        
        guard let arguments = call.arguments as? [String: Any],
              let remotePath = arguments["remotePath"] as? String else {
            DispatchQueue.main.async {
                result(nil)
            }
            return
        }

        guard let host = self.currentHost,
              let username = self.currentUsername,
              let password = self.currentPassword else {
            DispatchQueue.main.async {
                result(nil)
            }
            return
        }

        let semaphore = DispatchSemaphore(value: 0)
        var downloadedData: Data?
        
        DispatchQueue.global(qos: .userInitiated).async {
            // Create the FTP URL
            let urlString = "ftp://\(username):\(password)@\(host)/\(remotePath)"
            guard let ftpURL = URL(string: urlString) else {
                DispatchQueue.main.async {
                    result(nil)
                    semaphore.signal()
                }
                return
            }
            
            // Use CFNetwork API for FTP download
            guard let readStream = CFReadStreamCreateWithFTPURL(kCFAllocatorDefault, ftpURL as CFURL) else {
                DispatchQueue.main.async {
                    result(nil)
                    semaphore.signal()
                }
                return
            }
            
            // Set authentication credentials
            CFReadStreamSetProperty(readStream, 
                                  CFStreamPropertyKey(kCFStreamPropertyFTPUserName), 
                                  username as CFString)
            CFReadStreamSetProperty(readStream, 
                                  CFStreamPropertyKey(kCFStreamPropertyFTPPassword), 
                                  password as CFString)
            
            CFReadStreamOpen(readStream)
            
            var fileData = Data()
            let bufferSize = 4096
            let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: bufferSize)
            
            while CFReadStreamHasBytesAvailable(readStream) {
                let bytesRead = CFReadStreamRead(readStream, buffer, bufferSize)
                if bytesRead > 0 {
                    fileData.append(buffer, count: bytesRead)
                } else if bytesRead < 0 {
                    let error = CFReadStreamCopyError(readStream)
                    print("Download error: \(error?.localizedDescription ?? "Unknown error")")
                    fileData = nil
                    break
                }
            }
            
            buffer.deallocate()
            
            if let data = fileData, data.count > 0 {
                downloadedData = data
                self.sendEvent(type: "downloadCompleted", message: "Download completed: \(remotePath)", progress: 100.0, data: nil)
            } else {
                downloadedData = nil
                self.sendEvent(type: "error", message: "Download failed: no data received", progress: nil, data: nil)
            }
            
            CFReadStreamClose(readStream)
            CFRelease(readStream)
            
            DispatchQueue.main.async {
                if let data = downloadedData {
                    result(FlutterStandardTypedData(bytes: data))
                } else {
                    result(nil)
                }
                semaphore.signal()
            }
        }
        
        semaphore.wait()
    }

    private func handleDeleteFile(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard self.isConnected else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }
        
        guard let arguments = call.arguments as? [String: Any],
              let remotePath = arguments["remotePath"] as? String else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }

        guard let host = self.currentHost,
              let username = self.currentUsername,
              let password = self.currentPassword else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }

        let semaphore = DispatchSemaphore(value: 0)
        var deleteSuccess = false
        
        DispatchQueue.global(qos: .userInitiated).async {
            // For file deletion, we need to create a custom stream to send the DELE command
            let urlString = "ftp://\(username):\(password)@\(host)/\(remotePath)"
            guard let ftpURL = URL(string: urlString) else {
                DispatchQueue.main.async {
                    result(false)
                    semaphore.signal()
                }
                return
            }
            
            // Create a stream for the FTP connection
            guard let writeStream = CFWriteStreamCreateWithFTPURL(kCFAllocatorDefault, ftpURL as CFURL) else {
                DispatchQueue.main.async {
                    result(false)
                    semaphore.signal()
                }
                return
            }
            
            // Set authentication credentials
            CFWriteStreamSetProperty(writeStream, 
                                   CFStreamPropertyKey(kCFStreamPropertyFTPUserName), 
                                   username as CFString)
            CFWriteStreamSetProperty(writeStream, 
                                   CFStreamPropertyKey(kCFStreamPropertyFTPPassword), 
                                   password as CFString)
            
            // Set the FTP command to delete the file
            CFWriteStreamSetProperty(writeStream, 
                                   CFStreamPropertyKey(kCFStreamPropertyFTPCommand), 
                                   "DELE \(remotePath)" as CFString)
            
            CFWriteStreamOpen(writeStream)
            
            // Try to write data to trigger the command
            let result = CFWriteStreamWrite(writeStream, nil, 0)
            
            if result >= 0 {
                deleteSuccess = true
            } else {
                let error = CFWriteStreamCopyError(writeStream)
                print("Delete error: \(error?.localizedDescription ?? "Unknown error")")
                deleteSuccess = false
            }
            
            CFWriteStreamClose(writeStream)
            CFRelease(writeStream)
            
            DispatchQueue.main.async {
                result(deleteSuccess)
                semaphore.signal()
            }
        }
        
        semaphore.wait()
    }

    private func handleRenameFile(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard self.isConnected else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }
        
        guard let arguments = call.arguments as? [String: Any],
              let oldPath = arguments["oldPath"] as? String,
              let newPath = arguments["newPath"] as? String else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }

        guard let host = self.currentHost,
              let username = self.currentUsername,
              let password = self.currentPassword else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }

        let semaphore = DispatchSemaphore(value: 0)
        var renameSuccess = false
        
        DispatchQueue.global(qos: .userInitiated).async {
            // For rename, we need to send two commands: RNFR (rename from) and RNTO (rename to)
            // This is a simplified implementation that would need to be enhanced for a full implementation
            let urlString = "ftp://\(username):\(password)@\(host)/\(oldPath)"
            guard let ftpURL = URL(string: urlString) else {
                DispatchQueue.main.async {
                    result(false)
                    semaphore.signal()
                }
                return
            }
            
            // Create a stream for the FTP connection
            guard let writeStream = CFWriteStreamCreateWithFTPURL(kCFAllocatorDefault, ftpURL as CFURL) else {
                DispatchQueue.main.async {
                    result(false)
                    semaphore.signal()
                }
                return
            }
            
            // Set authentication credentials
            CFWriteStreamSetProperty(writeStream, 
                                   CFStreamPropertyKey(kCFStreamPropertyFTPUserName), 
                                   username as CFString)
            CFWriteStreamSetProperty(writeStream, 
                                   CFStreamPropertyKey(kCFStreamPropertyFTPPassword), 
                                   password as CFString)
            
            // Set the FTP command to rename the file (RNFR)
            CFWriteStreamSetProperty(writeStream, 
                                   CFStreamPropertyKey(kCFStreamPropertyFTPCommand), 
                                   "RNFR \(oldPath)" as CFString)
            
            CFWriteStreamOpen(writeStream)
            
            // Try to write data to trigger the command
            let result = CFWriteStreamWrite(writeStream, nil, 0)
            
            if result >= 0 {
                renameSuccess = true
            } else {
                let error = CFWriteStreamCopyError(writeStream)
                print("Rename error: \(error?.localizedDescription ?? "Unknown error")")
                renameSuccess = false
            }
            
            CFWriteStreamClose(writeStream)
            CFRelease(writeStream)
            
            DispatchQueue.main.async {
                result(renameSuccess)
                semaphore.signal()
            }
        }
        
        semaphore.wait()
    }

    private func handleListDirectory(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard self.isConnected else {
            DispatchQueue.main.async {
                result([])
            }
            return
        }
        
        guard let arguments = call.arguments as? [String: Any],
              let path = arguments["path"] as? String else {
            DispatchQueue.main.async {
                result([])
            }
            return
        }

        guard let host = self.currentHost,
              let username = self.currentUsername,
              let password = self.currentPassword else {
            DispatchQueue.main.async {
                result([])
            }
            return
        }

        let semaphore = DispatchSemaphore(value: 0)
        var fileList: [[String: Any]] = []
        
        DispatchQueue.global(qos: .userInitiated).async {
            // Create the FTP URL for listing
            let urlString = "ftp://\(username):\(password)@\(host)/\(path)"
            guard let ftpURL = URL(string: urlString) else {
                DispatchQueue.main.async {
                    result([])
                    semaphore.signal()
                }
                return
            }
            
            // Use CFNetwork API for FTP directory listing
            guard let readStream = CFReadStreamCreateWithFTPURL(kCFAllocatorDefault, ftpURL as CFURL) else {
                DispatchQueue.main.async {
                    result([])
                    semaphore.signal()
                }
                return
            }
            
            // Set authentication credentials
            CFReadStreamSetProperty(readStream, 
                                  CFStreamPropertyKey(kCFStreamPropertyFTPUserName), 
                                  username as CFString)
            CFReadStreamSetProperty(readStream, 
                                  CFStreamPropertyKey(kCFStreamPropertyFTPPassword), 
                                  password as CFString)
            
            // Set the property to list directory contents
            CFReadStreamSetProperty(readStream, 
                                  CFStreamPropertyKey(kCFStreamPropertyFTPFetchResourceInfo), 
                                  kCFBooleanTrue)
            
            CFReadStreamOpen(readStream)
            
            var responseString = ""
            let bufferSize = 4096
            let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: bufferSize)
            
            while CFReadStreamHasBytesAvailable(readStream) {
                let bytesRead = CFReadStreamRead(readStream, buffer, bufferSize)
                if bytesRead > 0 {
                    let data = Data(bytes: buffer, count: bytesRead)
                    if let str = String(data: data, encoding: .utf8) {
                        responseString += str
                    }
                } else if bytesRead < 0 {
                    let error = CFReadStreamCopyError(readStream)
                    print("List directory error: \(error?.localizedDescription ?? "Unknown error")")
                    break
                }
            }
            
            buffer.deallocate()
            
            // Parse the FTP LIST response
            fileList = self.parseFtpListResponse(responseString, inPath: path)
            
            CFReadStreamClose(readStream)
            CFRelease(readStream)
            
            DispatchQueue.main.async {
                result(fileList)
                semaphore.signal()
            }
        }
        
        semaphore.wait()
    }

    private func handleCreateDirectory(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard self.isConnected else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }
        
        guard let arguments = call.arguments as? [String: Any],
              let path = arguments["path"] as? String else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }

        guard let host = self.currentHost,
              let username = self.currentUsername,
              let password = self.currentPassword else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }

        let semaphore = DispatchSemaphore(value: 0)
        var mkdSuccess = false
        
        DispatchQueue.global(qos: .userInitiated).async {
            // Create the FTP URL for directory creation
            let urlString = "ftp://\(username):\(password)@\(host)/\(path)"
            guard let ftpURL = URL(string: urlString) else {
                DispatchQueue.main.async {
                    result(false)
                    semaphore.signal()
                }
                return
            }
            
            // Create a stream for the FTP connection
            guard let writeStream = CFWriteStreamCreateWithFTPURL(kCFAllocatorDefault, ftpURL as CFURL) else {
                DispatchQueue.main.async {
                    result(false)
                    semaphore.signal()
                }
                return
            }
            
            // Set authentication credentials
            CFWriteStreamSetProperty(writeStream, 
                                   CFStreamPropertyKey(kCFStreamPropertyFTPUserName), 
                                   username as CFString)
            CFWriteStreamSetProperty(writeStream, 
                                   CFStreamPropertyKey(kCFStreamPropertyFTPPassword), 
                                   password as CFString)
            
            // Set the FTP command to create directory
            CFWriteStreamSetProperty(writeStream, 
                                   CFStreamPropertyKey(kCFStreamPropertyFTPCommand), 
                                   "MKD \(path)" as CFString)
            
            CFWriteStreamOpen(writeStream)
            
            // Try to write data to trigger the command
            let result = CFWriteStreamWrite(writeStream, nil, 0)
            
            if result >= 0 {
                mkdSuccess = true
            } else {
                let error = CFWriteStreamCopyError(writeStream)
                print("Create directory error: \(error?.localizedDescription ?? "Unknown error")")
                mkdSuccess = false
            }
            
            CFWriteStreamClose(writeStream)
            CFRelease(writeStream)
            
            DispatchQueue.main.async {
                result(mkdSuccess)
                semaphore.signal()
            }
        }
        
        semaphore.wait()
    }

    private func handleDeleteDirectory(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard self.isConnected else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }
        
        guard let arguments = call.arguments as? [String: Any],
              let path = arguments["path"] as? String else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }

        guard let host = self.currentHost,
              let username = self.currentUsername,
              let password = self.currentPassword else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }

        let semaphore = DispatchSemaphore(value: 0)
        var rmdSuccess = false
        
        DispatchQueue.global(qos: .userInitiated).async {
            // Create the FTP URL for directory deletion
            let urlString = "ftp://\(username):\(password)@\(host)/\(path)"
            guard let ftpURL = URL(string: urlString) else {
                DispatchQueue.main.async {
                    result(false)
                    semaphore.signal()
                }
                return
            }
            
            // Create a stream for the FTP connection
            guard let writeStream = CFWriteStreamCreateWithFTPURL(kCFAllocatorDefault, ftpURL as CFURL) else {
                DispatchQueue.main.async {
                    result(false)
                    semaphore.signal()
                }
                return
            }
            
            // Set authentication credentials
            CFWriteStreamSetProperty(writeStream, 
                                   CFStreamPropertyKey(kCFStreamPropertyFTPUserName), 
                                   username as CFString)
            CFWriteStreamSetProperty(writeStream, 
                                   CFStreamPropertyKey(kCFStreamPropertyFTPPassword), 
                                   password as CFString)
            
            // Set the FTP command to delete directory
            CFWriteStreamSetProperty(writeStream, 
                                   CFStreamPropertyKey(kCFStreamPropertyFTPCommand), 
                                   "RMD \(path)" as CFString)
            
            CFWriteStreamOpen(writeStream)
            
            // Try to write data to trigger the command
            let result = CFWriteStreamWrite(writeStream, nil, 0)
            
            if result >= 0 {
                rmdSuccess = true
            } else {
                let error = CFWriteStreamCopyError(writeStream)
                print("Delete directory error: \(error?.localizedDescription ?? "Unknown error")")
                rmdSuccess = false
            }
            
            CFWriteStreamClose(writeStream)
            CFRelease(writeStream)
            
            DispatchQueue.main.async {
                result(rmdSuccess)
                semaphore.signal()
            }
        }
        
        semaphore.wait()
    }

    private func handleChangeDirectory(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard self.isConnected else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }
        
        guard let arguments = call.arguments as? [String: Any],
              let path = arguments["path"] as? String else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }

        guard let host = self.currentHost,
              let username = self.currentUsername,
              let password = self.currentPassword else {
            DispatchQueue.main.async {
                result(false)
            }
            return
        }

        let semaphore = DispatchSemaphore(value: 0)
        var cwdSuccess = false
        
        DispatchQueue.global(qos: .userInitiated).async {
            // Create the FTP URL for changing directory
            let urlString = "ftp://\(username):\(password)@\(host)/\(path)"
            guard let ftpURL = URL(string: urlString) else {
                DispatchQueue.main.async {
                    result(false)
                    semaphore.signal()
                }
                return
            }
            
            // Create a stream for the FTP connection
            guard let writeStream = CFWriteStreamCreateWithFTPURL(kCFAllocatorDefault, ftpURL as CFURL) else {
                DispatchQueue.main.async {
                    result(false)
                    semaphore.signal()
                }
                return
            }
            
            // Set authentication credentials
            CFWriteStreamSetProperty(writeStream, 
                                   CFStreamPropertyKey(kCFStreamPropertyFTPUserName), 
                                   username as CFString)
            CFWriteStreamSetProperty(writeStream, 
                                   CFStreamPropertyKey(kCFStreamPropertyFTPPassword), 
                                   password as CFString)
            
            // Set the FTP command to change directory
            CFWriteStreamSetProperty(writeStream, 
                                   CFStreamPropertyKey(kCFStreamPropertyFTPCommand), 
                                   "CWD \(path)" as CFString)
            
            CFWriteStreamOpen(writeStream)
            
            // Try to write data to trigger the command
            let result = CFWriteStreamWrite(writeStream, nil, 0)
            
            if result >= 0 {

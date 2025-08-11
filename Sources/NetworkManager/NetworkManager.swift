
//
//  NetworkStatusDelegate.swift
//  ChatBotAssistant
//
//  Created by Macgenics on 11/08/2025.
//


import Foundation
import Network
#if canImport(Combine)
import Combine
#endif

/// A small, thread-safe network monitor for macOS AppKit apps.
/// - Features:
///   - Uses `NWPathMonitor` to watch network changes.
///   - Singleton for easy global access.
///   - Supports delegate, NotificationCenter, Combine publisher (if available), and closure callbacks.
///   - Synchronous `isConnected` property (reflects last-known state).

public protocol NetworkStatusDelegate: AnyObject {
    func networkStatusDidChange(isConnected: Bool)
}

public final class NetworkManager {
    public static let shared = NetworkManager()

    /// Notification posted on status changes. userInfo["isConnected"] -> Bool
    public static let statusChangedNotification = Notification.Name("NetworkManager.statusChanged")

    private let monitor: NWPathMonitor
    private let queue = DispatchQueue(label: "com.yourapp.network-monitor")

    private var currentPath: NWPath?
    private var isMonitoring = false

    // Delegate (weak)
    public weak var delegate: NetworkStatusDelegate?

    // Closure callback for simple usage
    public var statusChangeHandler: ((Bool) -> Void)?

    #if canImport(Combine)
    public private(set) var publisher = PassthroughSubject<Bool, Never>()
    #endif

    private init() {
        monitor = NWPathMonitor()
    }

    deinit {
        stopMonitoring()
    }

    /// Start monitoring network changes. Safe to call multiple times.
    public func startMonitoring() {
        guard !isMonitoring else { return }
        isMonitoring = true

        monitor.pathUpdateHandler = { [weak self] path in
            guard let self = self else { return }
            self.currentPath = path
            let connected = path.status == .satisfied

            // Deliver on main thread because UI likely listens.
            DispatchQueue.main.async {
                self.delegate?.networkStatusDidChange(isConnected: connected)
                self.statusChangeHandler?(connected)
                NotificationCenter.default.post(name: NetworkManager.statusChangedNotification,
                                                object: self,
                                                userInfo: ["isConnected": connected])
                #if canImport(Combine)
                self.publisher.send(connected)
                #endif
            }
        }

        monitor.start(queue: queue)

        // capture initial state if available (monitor may call immediately)
        // Wait a short moment and capture currentPath if updated.
    }

    /// Stop monitoring
    public func stopMonitoring() {
        guard isMonitoring else { return }
        monitor.cancel()
        isMonitoring = false
    }

    /// Last known connection state. Returns `true` if the last observed path was `.satisfied`.
    /// If monitoring hasn't started yet, this will return `false` (conservative).
    public var isConnected: Bool {
        return currentPath?.status == .satisfied
    }

    /// A convenience async check that attempts to hit a lightweight URL to verify internet access.
    /// Useful if you need to know "can reach internet" vs. "has an active network interface".
    /// - Parameters:
    ///   - url: URL to try (default: https://clients3.google.com/generate_204 — lightweight 204 response).
    ///   - timeout: request timeout in seconds.
    ///   - completion: returns true if request succeeded (HTTP 200..299 or 204), false otherwise.
    public func verifyInternetAccess(
        url: URL = URL(string: "https://clients3.google.com/generate_204")!,
        timeout: TimeInterval = 5,
        completion: @escaping (Bool) -> Void
    ) {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: timeout)
        request.httpMethod = "GET"

        let task = URLSession.shared.dataTask(with: request) { data, response, error in
            if let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) || http.statusCode == 204 {
                DispatchQueue.main.async { completion(true) }
            } else {
                DispatchQueue.main.async { completion(false) }
            }
        }
        task.resume()
    }
}


// MARK: - Usage Examples (copy into your AppDelegate / ViewController)

/*
// 1) Start monitoring early (e.g., applicationDidFinishLaunching)
NetworkManager.shared.startMonitoring()

// 2) Read current state
let connected = NetworkManager.shared.isConnected
print("Connected: \(connected)")

// 3) Use delegate
class SomeController: NetworkStatusDelegate {
    init() { NetworkManager.shared.delegate = self }
    func networkStatusDidChange(isConnected: Bool) {
        print("delegate: connected=\(isConnected)")
    }
}

// 4) Use closure
NetworkManager.shared.statusChangeHandler = { isConnected in
    print("closure: connected=\(isConnected)")
}

// 5) Observe NotificationCenter
NotificationCenter.default.addObserver(forName: NetworkManager.statusChangedNotification, object: nil, queue: .main) { note in
    if let connected = note.userInfo?["isConnected"] as? Bool {
        print("notification: connected=\(connected)")
    }
}

// 6) Verify actual internet access (optional)
NetworkManager.shared.verifyInternetAccess { hasInternet in
    print("verifyInternetAccess -> \(hasInternet)")
}
*/

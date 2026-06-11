import BackgroundTasks
import OSLog
import UIKit

private enum BackgroundExecutionLog {
    static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "Santago",
        category: "BackgroundExecution"
    )
}

@MainActor
final class UIKitBackgroundExecutionManager: BackgroundExecutionManaging {
    private static let continuedProcessingName = "albumImageCaching"
    private static var continuedProcessingIdentifierPrefix: String {
        let bundleIdentifier = Bundle.main.bundleIdentifier ?? "Santago"
        return "\(bundleIdentifier).\(continuedProcessingName)"
    }

    private static var continuedProcessingPermittedIdentifier: String {
        "\(continuedProcessingIdentifierPrefix).*"
    }

    private var continuedProcessingSessions: [String: ContinuedProcessingSession] = [:]

    func beginTask(
        named name: String,
        onExpiration: @escaping () -> Void
    ) -> BackgroundExecutionToken {
        BackgroundExecutionLog.logger.info(
            "Background task requested name=\(name, privacy: .public) os=\(ProcessInfo.processInfo.operatingSystemVersionString, privacy: .public)"
        )

        if #available(iOS 26.0, *) {
            if let continuedProcessingToken = beginContinuedProcessingTask(
                named: name,
                onExpiration: onExpiration
            ) {
                BackgroundExecutionLog.logger.info(
                    "Using BGContinuedProcessingTask for name=\(name, privacy: .public)"
                )
                return continuedProcessingToken
            }

            BackgroundExecutionLog.logger.info(
                "BGContinuedProcessingTask unavailable or submit failed; falling back to UIApplication background task"
            )
        } else {
            BackgroundExecutionLog.logger.info(
                "iOS version is below 26.0; using UIApplication background task"
            )
        }

        return beginUIKitBackgroundTask(
            named: name,
            onExpiration: onExpiration
        )
    }

    private func beginUIKitBackgroundTask(
        named name: String,
        onExpiration: @escaping () -> Void
    ) -> BackgroundExecutionToken {
        var identifier = UIBackgroundTaskIdentifier.invalid
        identifier = UIApplication.shared.beginBackgroundTask(withName: name) {
            BackgroundExecutionLog.logger.warning(
                "UIApplication background task expired name=\(name, privacy: .public) identifier=\(identifier.rawValue)"
            )
            onExpiration()
            if identifier != .invalid {
                UIApplication.shared.endBackgroundTask(identifier)
                identifier = .invalid
            }
        }

        if identifier == .invalid {
            BackgroundExecutionLog.logger.error(
                "UIApplication background task did not start name=\(name, privacy: .public)"
            )
        } else {
            BackgroundExecutionLog.logger.info(
                "UIApplication background task started name=\(name, privacy: .public) identifier=\(identifier.rawValue)"
            )
        }

        return BackgroundExecutionToken(
            endAction: {
                if identifier != .invalid {
                    BackgroundExecutionLog.logger.info(
                        "UIApplication background task ended name=\(name, privacy: .public) identifier=\(identifier.rawValue)"
                    )
                    UIApplication.shared.endBackgroundTask(identifier)
                    identifier = .invalid
                }
            },
            progressAction: { completedCount, totalCount in
                BackgroundExecutionLog.logger.debug(
                    "UIApplication fallback progress name=\(name, privacy: .public) completed=\(completedCount) total=\(totalCount)"
                )
            },
            titleAction: { title, subtitle in
                BackgroundExecutionLog.logger.debug(
                    "UIApplication fallback title update ignored title=\(title, privacy: .public) subtitle=\(subtitle, privacy: .public)"
                )
            }
        )
    }

    @available(iOS 26.0, *)
    private func beginContinuedProcessingTask(
        named name: String,
        onExpiration: @escaping () -> Void
    ) -> BackgroundExecutionToken? {
        BackgroundExecutionLog.logger.info(
            "Attempting BGContinuedProcessingTask name=\(name, privacy: .public) permittedIdentifier=\(Self.continuedProcessingPermittedIdentifier, privacy: .public)"
        )

        let identifier = "\(Self.continuedProcessingIdentifierPrefix).\(UUID().uuidString)"
        guard registerContinuedProcessingHandler(identifier: identifier) else {
            BackgroundExecutionLog.logger.error(
                "BGContinuedProcessingTask handler registration unavailable identifier=\(identifier, privacy: .public)"
            )
            return nil
        }

        let session = ContinuedProcessingSession(
            title: name,
            subtitle: "Preparing album previews",
            onExpiration: onExpiration
        )
        let request = BGContinuedProcessingTaskRequest(
            identifier: identifier,
            title: name,
            subtitle: "Preparing album previews"
        )
        request.strategy = .fail
        continuedProcessingSessions[identifier] = session

        do {
            try BGTaskScheduler.shared.submit(request)
            BackgroundExecutionLog.logger.info(
                "BGContinuedProcessingTask submitted identifier=\(identifier, privacy: .public) strategy=fail"
            )
        } catch {
            let nsError = error as NSError
            BackgroundExecutionLog.logger.error(
                "BGContinuedProcessingTask submit failed identifier=\(identifier, privacy: .public) domain=\(nsError.domain, privacy: .public) code=\(nsError.code) message=\(nsError.localizedDescription, privacy: .public)"
            )
            continuedProcessingSessions[identifier] = nil
            return nil
        }

        return BackgroundExecutionToken(
            endAction: { [weak self, weak session] success in
                BackgroundExecutionLog.logger.info(
                    "BGContinuedProcessingTask token ended identifier=\(identifier, privacy: .public) success=\(success)"
                )
                session?.end(success: success)
                self?.continuedProcessingSessions[identifier] = nil
            },
            progressAction: { [weak session] completedCount, totalCount in
                session?.updateProgress(
                    completedCount: completedCount,
                    totalCount: totalCount
                )
            },
            titleAction: { [weak session] title, subtitle in
                session?.updateTitle(title, subtitle: subtitle)
            }
        )
    }

    @available(iOS 26.0, *)
    private func registerContinuedProcessingHandler(identifier: String) -> Bool {
        BackgroundExecutionLog.logger.info(
            "Registering BGContinuedProcessingTask handler identifier=\(identifier, privacy: .public)"
        )
        let didRegister = BGTaskScheduler.shared.register(
            forTaskWithIdentifier: identifier,
            using: .main
        ) { [weak self] task in
            guard let task = task as? BGContinuedProcessingTask else {
                BackgroundExecutionLog.logger.error(
                    "BGTaskScheduler delivered unexpected task type identifier=\(task.identifier, privacy: .public)"
                )
                task.setTaskCompleted(success: false)
                return
            }

            Task { @MainActor in
                BackgroundExecutionLog.logger.info(
                    "BGContinuedProcessingTask handler delivered identifier=\(task.identifier, privacy: .public)"
                )
                self?.attachContinuedProcessingTask(task)
            }
        }
        BackgroundExecutionLog.logger.info(
            "BGContinuedProcessingTask handler registration result=\(didRegister) identifier=\(identifier, privacy: .public)"
        )

        return didRegister
    }

    @available(iOS 26.0, *)
    private func attachContinuedProcessingTask(_ task: BGContinuedProcessingTask) {
        guard let session = continuedProcessingSessions[task.identifier] else {
            BackgroundExecutionLog.logger.error(
                "BGContinuedProcessingTask delivered without matching session identifier=\(task.identifier, privacy: .public)"
            )
            task.setTaskCompleted(success: false)
            return
        }

        BackgroundExecutionLog.logger.info(
            "BGContinuedProcessingTask attached identifier=\(task.identifier, privacy: .public)"
        )
        session.attach(task)
    }
}

@MainActor
struct NoOpBackgroundExecutionManager: BackgroundExecutionManaging {
    func beginTask(
        named name: String,
        onExpiration: @escaping () -> Void
    ) -> BackgroundExecutionToken {
        BackgroundExecutionToken {}
    }
}

@MainActor
private final class ContinuedProcessingSession {
    private let onExpiration: () -> Void
    private var continuedTask: AnyObject?
    private var title: String
    private var subtitle: String
    private var completedCount = 0
    private var totalCount = 1
    private var didEnd = false
    private var completionSuccess = true
    private var lastLoggedProgressBucket = -1

    init(
        title: String,
        subtitle: String,
        onExpiration: @escaping () -> Void
    ) {
        self.title = title
        self.subtitle = subtitle
        self.onExpiration = onExpiration
    }

    @available(iOS 26.0, *)
    func attach(_ task: BGContinuedProcessingTask) {
        continuedTask = task
        BackgroundExecutionLog.logger.info(
            "BGContinuedProcessingTask session attached title=\(self.title, privacy: .public) subtitle=\(self.subtitle, privacy: .public)"
        )
        task.expirationHandler = { [weak self] in
            Task { @MainActor in
                self?.expire()
            }
        }

        updateTaskTitle(task)
        updateTaskProgress(task)

        if didEnd {
            completeTaskIfAttached()
        }
    }

    func updateProgress(completedCount: Int, totalCount: Int) {
        self.completedCount = max(completedCount, 0)
        self.totalCount = max(totalCount, 1)
        logProgressIfNeeded()

        if #available(iOS 26.0, *),
           let task = continuedTask as? BGContinuedProcessingTask {
            updateTaskProgress(task)
        }
    }

    func updateTitle(_ title: String, subtitle: String) {
        self.title = title
        self.subtitle = subtitle
        BackgroundExecutionLog.logger.debug(
            "BGContinuedProcessingTask title update title=\(title, privacy: .public) subtitle=\(subtitle, privacy: .public) attached=\(self.continuedTask != nil)"
        )

        if #available(iOS 26.0, *),
           let task = continuedTask as? BGContinuedProcessingTask {
            updateTaskTitle(task)
        }
    }

    func end(success: Bool) {
        didEnd = true
        completionSuccess = success
        BackgroundExecutionLog.logger.info(
            "BGContinuedProcessingTask session end success=\(success) attached=\(self.continuedTask != nil)"
        )
        completeTaskIfAttached()
    }

    private func expire() {
        BackgroundExecutionLog.logger.warning(
            "BGContinuedProcessingTask session expired"
        )
        onExpiration()
        end(success: false)
    }

    private func completeTaskIfAttached() {
        if #available(iOS 26.0, *),
           let task = continuedTask as? BGContinuedProcessingTask {
            task.expirationHandler = nil
            task.setTaskCompleted(success: completionSuccess)
            BackgroundExecutionLog.logger.info(
                "BGContinuedProcessingTask completed success=\(self.completionSuccess)"
            )
            continuedTask = nil
        }
    }

    private func logProgressIfNeeded() {
        let bucket = completedCount >= totalCount ? 10 : completedCount * 10 / totalCount
        guard bucket != lastLoggedProgressBucket else {
            return
        }

        lastLoggedProgressBucket = bucket
        BackgroundExecutionLog.logger.debug(
            "BGContinuedProcessingTask progress completed=\(self.completedCount) total=\(self.totalCount) attached=\(self.continuedTask != nil)"
        )
    }

    @available(iOS 26.0, *)
    private func updateTaskTitle(_ task: BGContinuedProcessingTask) {
        task.updateTitle(title, subtitle: subtitle)
    }

    @available(iOS 26.0, *)
    private func updateTaskProgress(_ task: BGContinuedProcessingTask) {
        let total = max(totalCount, 1)
        task.progress.totalUnitCount = Int64(total)
        task.progress.completedUnitCount = Int64(min(completedCount, total))
    }
}

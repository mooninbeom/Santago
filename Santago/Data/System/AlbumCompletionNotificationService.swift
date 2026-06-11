import Foundation
import UserNotifications

@MainActor
final class LocalAlbumCompletionNotificationService: AlbumCompletionNotifying {
    private let center: UNUserNotificationCenter

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    func prepareForAlbumPreparationCompletionNotification() async -> Bool {
        let settings = await center.notificationSettings()

        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        case .denied:
            return false
        @unknown default:
            return false
        }
    }

    func notifyAlbumPreparationCompleted(albumCount: Int, photoCount: Int) async {
        guard albumCount > 0 || photoCount > 0 else {
            return
        }

        guard await prepareForAlbumPreparationCompletionNotification() else {
            return
        }

        let content = UNMutableNotificationContent()
        content.title = "산행 앨범 준비 완료"
        content.body = completionMessage(albumCount: albumCount, photoCount: photoCount)
        content.sound = .default
        content.threadIdentifier = "santago.album.preparation"
        content.categoryIdentifier = "SANTAGO_ALBUM_PREPARATION"

        let request = UNNotificationRequest(
            identifier: "santago.album.preparation.completed",
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        )

        try? await center.add(request)
    }

    private func completionMessage(albumCount: Int, photoCount: Int) -> String {
        if albumCount > 0, photoCount > 0 {
            return "\(albumCount)개의 산행 앨범과 \(photoCount)장의 미리보기를 정리했어요."
        }

        if photoCount > 0 {
            return "\(photoCount)장의 앨범 미리보기를 정리했어요."
        }

        return "산행 앨범을 모두 정리했어요."
    }
}

@MainActor
struct NoOpAlbumCompletionNotificationService: AlbumCompletionNotifying {
    func prepareForAlbumPreparationCompletionNotification() async -> Bool {
        false
    }

    func notifyAlbumPreparationCompleted(albumCount: Int, photoCount: Int) async {}
}

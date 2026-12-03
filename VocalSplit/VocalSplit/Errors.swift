import Foundation

enum AppError: LocalizedError {
    case noAudioTrack
    case readFailed
    case emptyAudio
    case modelMissing
    case unsupported
    case copyFailed

    var errorDescription: String? {
        switch self {
        case .noAudioTrack: "این فایل صدا ندارد. یک ویدیو یا آهنگ دیگر انتخاب کنید."
        case .readFailed: "خواندن صدای فایل ممکن نشد. شاید فایل خراب یا محافظت‌شده باشد."
        case .emptyAudio: "صدای قابل پردازشی در این فایل پیدا نشد."
        case .modelMissing: "مدل جداسازی داخل برنامه پیدا نشد. لطفاً نسخهٔ تازهٔ برنامه را نصب کنید."
        case .unsupported: "این نوع فایل پشتیبانی نمی‌شود."
        case .copyFailed: "دسترسی به فایل انتخاب‌شده ممکن نشد."
        }
    }

    static func friendly(_ error: Error) -> String {
        if let app = error as? AppError { return app.errorDescription ?? "خطای ناشناخته" }
        if error is CancellationError { return "جداسازی لغو شد." }
        let ns = error as NSError
        if ns.domain == NSCocoaErrorDomain, ns.code == NSFileWriteOutOfSpaceError {
            return "فضای خالی گوشی کافی نیست. کمی فضا آزاد کنید و دوباره امتحان کنید."
        }
        if ns.code == NSFileWriteOutOfSpaceError || ns.localizedDescription.lowercased().contains("space") {
            return "فضای خالی گوشی کافی نیست."
        }
        return "مشکلی پیش آمد: \(ns.localizedDescription)"
    }
}

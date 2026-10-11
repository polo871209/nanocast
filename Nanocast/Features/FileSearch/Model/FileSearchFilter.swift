import FileIndexing
import Foundation

extension FileSearchFilter {
    var title: String {
        switch self {
        case .all: return "All Types"
        case .folders: return "Folders"
        case .documents: return "Documents"
        case .images: return "Images"
        case .audio: return "Audio"
        case .video: return "Videos"
        case .archives: return "Archives"
        }
    }

    var systemImage: String {
        switch self {
        case .all: return "list.bullet"
        case .folders: return "folder"
        case .documents: return "doc.text"
        case .images: return "photo"
        case .audio: return "waveform"
        case .video: return "film"
        case .archives: return "archivebox"
        }
    }

    var emptyMessage: String {
        switch self {
        case .all: return "No files found"
        case .folders: return "No folders found"
        case .documents: return "No documents found"
        case .images: return "No images found"
        case .audio: return "No audio found"
        case .video: return "No videos found"
        case .archives: return "No archives found"
        }
    }
}

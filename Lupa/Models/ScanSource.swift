import Foundation

/// What the Map scans: a whole volume or one folder.
enum ScanSource: Hashable, Identifiable {
    case volume(Volume)
    case folder(URL, label: String)

    var id: String {
        switch self {
        case .volume(let v): return "volume:\(v.url.path)"
        case .folder(let u, _): return "folder:\(u.path)"
        }
    }
    var url: URL {
        switch self {
        case .volume(let v): return v.url
        case .folder(let u, _): return u
        }
    }
    var label: String {
        switch self {
        case .volume(let v): return v.name
        case .folder(_, let l): return l
        }
    }
    var systemImage: String {
        switch self {
        case .volume(let v): return v.isRootVolume ? "internaldrive" : (v.isRemovable || v.isEjectable ? "externaldrive" : "externaldrive.fill")
        case .folder(let u, _):
            if u.path == NSHomeDirectory() { return "house" }
            if u.path == "/Applications" { return "square.grid.2x2" }
            return "folder"
        }
    }
}

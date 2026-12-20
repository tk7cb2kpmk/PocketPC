import Compression
import Foundation

enum ZipError: LocalizedError {
    case invalidArchive
    case unsupportedCompression(UInt16)
    case decompressionFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidArchive:
            return "The selected file is not a valid ZIP archive."
        case .unsupportedCompression(let method):
            return "Unsupported ZIP compression method (\(method))."
        case .decompressionFailed(let name):
            return "Failed to extract entry: \(name)"
        }
    }
}

enum ZipExtractor {
    static func extract(zipURL: URL, to destinationURL: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: destinationURL, withIntermediateDirectories: true)

        let archiveData = try Data(contentsOf: zipURL, options: [.mappedIfSafe])
        guard archiveData.count >= 22 else {
            throw ZipError.invalidArchive
        }

        // Locate End of Central Directory (EOCD) signature 0x06054B50
        let maxSearch = min(archiveData.count, 65557)
        let searchStart = archiveData.count - maxSearch
        var eocdOffset: Int?

        var idx = archiveData.count - 22
        while idx >= searchStart {
            if readUInt32LE(archiveData, at: idx) == 0x06054B50 {
                eocdOffset = idx
                break
            }
            if idx == 0 { break }
            idx -= 1
        }

        guard let eocd = eocdOffset else {
            throw ZipError.invalidArchive
        }

        let entryCount = Int(readUInt16LE(archiveData, at: eocd + 10))
        let cdOffset = Int(readUInt32LE(archiveData, at: eocd + 16))
        guard cdOffset >= 0, cdOffset < archiveData.count else {
            throw ZipError.invalidArchive
        }

        let rootPath = destinationURL.standardizedFileURL.path
        var cursor = cdOffset

        for _ in 0..<entryCount {
            guard cursor + 46 <= archiveData.count,
                  readUInt32LE(archiveData, at: cursor) == 0x02014B50 else {
                break
            }

            let method = readUInt16LE(archiveData, at: cursor + 10)
            let compressedSize = Int(readUInt32LE(archiveData, at: cursor + 20))
            let uncompressedSize = Int(readUInt32LE(archiveData, at: cursor + 24))
            let nameLength = Int(readUInt16LE(archiveData, at: cursor + 28))
            let extraLength = Int(readUInt16LE(archiveData, at: cursor + 30))
            let commentLength = Int(readUInt16LE(archiveData, at: cursor + 32))
            let localHeaderOffset = Int(readUInt32LE(archiveData, at: cursor + 42))

            let nameStart = cursor + 46
            guard nameStart + nameLength <= archiveData.count else {
                throw ZipError.invalidArchive
            }

            let nameSlice = archiveData.subdata(in: nameStart..<(nameStart + nameLength))
            let entryName = String(data: nameSlice, encoding: .utf8)
                ?? String(data: nameSlice, encoding: .isoLatin1)
                ?? ""

            cursor = nameStart + nameLength + extraLength + commentLength

            if entryName.isEmpty || entryName.contains("__MACOSX/") {
                continue
            }

            let targetURL = destinationURL.appendingPathComponent(entryName).standardizedFileURL
            guard targetURL.path == rootPath || targetURL.path.hasPrefix(rootPath + "/") else {
                continue
            }

            if entryName.hasSuffix("/") {
                try fm.createDirectory(at: targetURL, withIntermediateDirectories: true)
                continue
            }

            guard localHeaderOffset >= 0,
                  localHeaderOffset + 30 <= archiveData.count,
                  readUInt32LE(archiveData, at: localHeaderOffset) == 0x04034B50 else {
                throw ZipError.invalidArchive
            }

            let localNameLen = Int(readUInt16LE(archiveData, at: localHeaderOffset + 26))
            let localExtraLen = Int(readUInt16LE(archiveData, at: localHeaderOffset + 28))
            let dataStart = localHeaderOffset + 30 + localNameLen + localExtraLen

            guard dataStart >= 0, dataStart + compressedSize <= archiveData.count else {
                throw ZipError.invalidArchive
            }

            try fm.createDirectory(at: targetURL.deletingLastPathComponent(), withIntermediateDirectories: true)

            let payload = archiveData.subdata(in: dataStart..<(dataStart + compressedSize))
            let outputData: Data

            switch method {
            case 0:
                outputData = payload
            case 8:
                outputData = try inflateRawDeflate(payload, expectedSize: uncompressedSize, entryName: entryName)
            default:
                throw ZipError.unsupportedCompression(method)
            }

            try outputData.write(to: targetURL, options: .atomic)
        }
    }

    private static func inflateRawDeflate(_ data: Data, expectedSize: Int, entryName: String) throws -> Data {
        if expectedSize == 0 {
            return Data()
        }
        guard !data.isEmpty else {
            throw ZipError.decompressionFailed(entryName)
        }

        let bufferSize = max(expectedSize, 64)
        var output = Data(count: bufferSize)
        let decodedCount: Int = data.withUnsafeBytes { srcRaw in
            guard let srcPtr = srcRaw.bindMemory(to: UInt8.self).baseAddress else {
                return 0
            }
            return output.withUnsafeMutableBytes { dstRaw in
                guard let dstPtr = dstRaw.bindMemory(to: UInt8.self).baseAddress else {
                    return 0
                }
                return compression_decode_buffer(
                    dstPtr,
                    bufferSize,
                    srcPtr,
                    data.count,
                    nil,
                    COMPRESSION_ZLIB
                )
            }
        }

        guard decodedCount > 0 else {
            throw ZipError.decompressionFailed(entryName)
        }

        output.count = decodedCount
        return output
    }

    private static func readUInt16LE(_ data: Data, at offset: Int) -> UInt16 {
        guard offset >= 0, offset + 2 <= data.count else { return 0 }
        let base = data.startIndex + offset
        return UInt16(data[base]) | (UInt16(data[base + 1]) << 8)
    }

    private static func readUInt32LE(_ data: Data, at offset: Int) -> UInt32 {
        guard offset >= 0, offset + 4 <= data.count else { return 0 }
        let base = data.startIndex + offset
        return UInt32(data[base])
            | (UInt32(data[base + 1]) << 8)
            | (UInt32(data[base + 2]) << 16)
            | (UInt32(data[base + 3]) << 24)
    }
}

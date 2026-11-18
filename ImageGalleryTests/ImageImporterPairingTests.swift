//
//  ImageImporterPairingTests.swift
//  ImageGalleryTests
//
//  RAW+JPEG 配对检测单元测试。
//

import Foundation
import Testing
@testable import ImageGallery

struct ImageImporterPairingTests {

    @Test func sameBasenameRawAndJPEGPair() {
        let jpeg = URL(fileURLWithPath: "/photos/IMG_0001.JPG")
        let raw = URL(fileURLWithPath: "/photos/IMG_0001.CR2")
        let (pairs, pairedRAWs) = ImageImporter.detectRawJPEGPairs(in: [jpeg, raw])

        #expect(pairs.count == 1)
        #expect(pairs.first?.jpegURL == jpeg)
        #expect(pairs.first?.rawURL == raw)
        #expect(pairedRAWs == Set([raw]))
    }

    @Test func caseInsensitiveBasenameMatching() {
        let jpeg = URL(fileURLWithPath: "/photos/img_0001.jpg")
        let raw = URL(fileURLWithPath: "/photos/IMG_0001.CR2")
        let (pairs, _) = ImageImporter.detectRawJPEGPairs(in: [jpeg, raw])

        #expect(pairs.count == 1)
        #expect(pairs.first?.jpegURL == jpeg)
        #expect(pairs.first?.rawURL == raw)
    }

    @Test func loneRAWDoesNotPair() {
        let raw = URL(fileURLWithPath: "/photos/IMG_0002.NEF")
        let (pairs, pairedRAWs) = ImageImporter.detectRawJPEGPairs(in: [raw])

        #expect(pairs.isEmpty)
        #expect(pairedRAWs.isEmpty)
    }

    @Test func oneJPEGPairsOnlyFirstRAW() {
        let jpeg = URL(fileURLWithPath: "/photos/IMG_0003.JPG")
        let raw1 = URL(fileURLWithPath: "/photos/IMG_0003.CR2")
        let raw2 = URL(fileURLWithPath: "/photos/IMG_0003.NEF")
        let (pairs, pairedRAWs) = ImageImporter.detectRawJPEGPairs(in: [jpeg, raw1, raw2])

        #expect(pairs.count == 1)
        #expect(pairs.first?.jpegURL == jpeg)
        #expect(pairs.first?.rawURL == raw1)
        #expect(pairedRAWs == Set([raw1]))
    }

    @Test func unrelatedBasenamesDoNotPair() {
        let jpeg = URL(fileURLWithPath: "/photos/IMG_0004.JPG")
        let raw = URL(fileURLWithPath: "/photos/IMG_0005.CR2")
        let (pairs, pairedRAWs) = ImageImporter.detectRawJPEGPairs(in: [jpeg, raw])

        #expect(pairs.isEmpty)
        #expect(pairedRAWs.isEmpty)
    }
}

//
//  RecycleBinServiceFactory.swift
//  ImageGallery
//
//  Narrow service-construction boundary for grid recycle-bin operations.
//

struct RecycleBinServiceFactory {
    typealias Factory = @MainActor (RecycleBinOperation) -> RecycleBinService?

    private let factory: Factory

    init(_ factory: @escaping Factory) {
        self.factory = factory
    }

    func callAsFunction(operation: RecycleBinOperation) -> RecycleBinService? {
        factory(operation)
    }

    static let disconnected = RecycleBinServiceFactory { _ in nil }
}

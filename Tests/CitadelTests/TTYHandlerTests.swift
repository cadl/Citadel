@testable import Citadel
import NIO
@preconcurrency import NIOSSH
import XCTest

final class TTYHandlerTests: XCTestCase {
    private struct ChannelFailed: Error {}

    /// A channel that fails mid-command (e.g. its connection closed) fails the command instead
    /// of returning the output received so far.
    func testAChannelErrorFailsTheCommand() throws {
        let channel = EmbeddedChannel()
        let done = channel.eventLoop.makePromise(of: ByteBuffer.self)
        try channel.pipeline.syncOperations.addHandler(TTYHandler(maxResponseSize: .max, done: done))
        try channel.writeInbound(SSHChannelData(type: .channel, data: .byteBuffer(ByteBuffer(string: "partial"))))

        channel.pipeline.fireErrorCaught(ChannelFailed())
        _ = try? channel.finish()

        XCTAssertThrowsError(try done.futureResult.wait()) { error in
            XCTAssertTrue(error is ChannelFailed, "\(error)")
        }
    }

    /// Without an error, the channel ending still returns the output, as before.
    func testACleanEndReturnsTheOutput() throws {
        let channel = EmbeddedChannel()
        let done = channel.eventLoop.makePromise(of: ByteBuffer.self)
        try channel.pipeline.syncOperations.addHandler(TTYHandler(maxResponseSize: .max, done: done))
        try channel.writeInbound(SSHChannelData(type: .channel, data: .byteBuffer(ByteBuffer(string: "all of it"))))

        _ = try channel.finish()

        XCTAssertEqual(String(buffer: try done.futureResult.wait()), "all of it")
    }
}

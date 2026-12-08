@testable import Citadel
import NIO
@preconcurrency import NIOSSH
import XCTest

final class ClientHandshakeHandlerTests: XCTestCase {
    private struct FatalSSHError: Error {}

    /// An error reaching the end of the pipeline closes the connection, also after login, so
    /// a session whose rekey failed doesn't stay open with its commands pending.
    func testAnErrorAfterLoginClosesTheConnection() throws {
        let channel = EmbeddedChannel()
        let handler = ClientHandshakeHandler(eventLoop: channel.eventLoop, loginTimeout: .seconds(10))
        try channel.pipeline.syncOperations.addHandler(handler)
        try channel.connect(to: SocketAddress(ipAddress: "127.0.0.1", port: 22)).wait()
        channel.pipeline.fireUserInboundEventTriggered(UserAuthSuccessEvent())
        XCTAssertNoThrow(try handler.authenticated.wait())
        XCTAssertTrue(channel.isActive)

        channel.pipeline.fireErrorCaught(FatalSSHError())

        XCTAssertFalse(channel.isActive)
    }

    /// Before login the error also fails the login, as it did before.
    func testAnErrorBeforeLoginFailsTheLoginAndClosesTheConnection() throws {
        let channel = EmbeddedChannel()
        let handler = ClientHandshakeHandler(eventLoop: channel.eventLoop, loginTimeout: .seconds(10))
        try channel.pipeline.syncOperations.addHandler(handler)
        try channel.connect(to: SocketAddress(ipAddress: "127.0.0.1", port: 22)).wait()

        channel.pipeline.fireErrorCaught(FatalSSHError())

        XCTAssertThrowsError(try handler.authenticated.wait()) { error in
            XCTAssertTrue(error is FatalSSHError, "\(error)")
        }
        XCTAssertFalse(channel.isActive)
    }
}

import XCTest
@testable import FlyByCore

final class LocalTriggerHTTPRequestParserTests: XCTestCase {
    func testRequestBufferWaitsForCompleteHeaderAcrossChunks() throws {
        var buffer = LocalTriggerHTTPRequestBuffer(maximumHeaderBytes: 512)

        XCTAssertEqual(
            buffer.append(Data("GET /fly?msg=Build".utf8)),
            .awaitingMoreData
        )
        XCTAssertEqual(
            buffer.append(Data("%20Success&skin=rocket HTTP/1.1\r\nHost: localhost:9999\r\n".utf8)),
            .awaitingMoreData
        )

        let result = buffer.append(Data("\r\nignored-body".utf8))
        guard case let .ready(request) = result else {
            return XCTFail("Expected a complete HTTP request header after final CRLFCRLF chunk")
        }

        XCTAssertFalse(request.contains("ignored-body"))
        XCTAssertEqual(
            LocalTriggerHTTPRequestParser.parse(request, port: 9999),
            .trigger(try XCTUnwrap(URL(string: "http://localhost:9999/fly?msg=Build%20Success&skin=rocket")))
        )
    }

    func testRequestBufferRejectsOversizedHeadersBeforeParsing() {
        var buffer = LocalTriggerHTTPRequestBuffer(maximumHeaderBytes: 16)

        XCTAssertEqual(
            buffer.append(Data("GET /fly HTTP/1.1".utf8)),
            .tooLarge
        )
    }

    func testParsesGETFlyRequestIntoLocalTriggerURL() throws {
        let request = """
        GET /fly?msg=Build%20Success&skin=rocket HTTP/1.1\r
        Host: localhost:9999\r
        \r

        """

        let route = LocalTriggerHTTPRequestParser.parse(request, port: 9999)

        XCTAssertEqual(
            route,
            .trigger(try XCTUnwrap(URL(string: "http://localhost:9999/fly?msg=Build%20Success&skin=rocket")))
        )
    }

    func testParsesAbsoluteLoopbackFlyRequestIntoLocalTriggerURL() throws {
        let request = """
        GET http://127.0.0.1:9999/fly?msg=Done&skin=ufo HTTP/1.1\r
        Host: 127.0.0.1:9999\r
        \r

        """

        let route = LocalTriggerHTTPRequestParser.parse(request, port: 9999)

        XCTAssertEqual(
            route,
            .trigger(try XCTUnwrap(URL(string: "http://localhost:9999/fly?msg=Done&skin=ufo")))
        )
    }

    func testRejectsHTTPSAbsoluteLoopbackTargetsBecauseLocalListenerIsPlainHTTP() {
        let request = """
        GET https://localhost:9999/fly?msg=WrongScheme&skin=rocket HTTP/1.1\r
        Host: localhost:9999\r
        \r

        """

        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(request, port: 9999), .unsupported)
    }

    func testRejectsAbsoluteLoopbackFlyRequestWithMismatchedPort() {
        let request = """
        GET http://127.0.0.1:1234/fly?msg=WrongPort&skin=rocket HTTP/1.1\r
        Host: 127.0.0.1:1234\r
        \r

        """

        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(request, port: 9999), .unsupported)
    }

    func testRejectsAbsoluteLoopbackFlyRequestWithoutExplicitListenerPort() {
        let httpDefaultPortTarget = """
        GET http://localhost/fly?msg=MissingPort&skin=rocket HTTP/1.1\r
        Host: localhost:9999\r
        \r

        """
        let httpsDefaultPortTarget = """
        GET https://localhost/fly?msg=MissingPort&skin=rocket HTTP/1.1\r
        Host: localhost:9999\r
        \r

        """

        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(httpDefaultPortTarget, port: 9999), .unsupported)
        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(httpsDefaultPortTarget, port: 9999), .unsupported)
    }

    func testRejectsOriginFormRequestWithNonLoopbackHostHeader() {
        let request = """
        GET /fly?msg=WrongHost&skin=rocket HTTP/1.1\r
        Host: example.com\r
        \r

        """

        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(request, port: 9999), .unsupported)
    }

    func testRejectsOriginFormRequestWithMismatchedHostPort() {
        let request = """
        GET /fly?msg=WrongPort&skin=rocket HTTP/1.1\r
        Host: localhost:1234\r
        \r

        """

        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(request, port: 9999), .unsupported)
    }

    func testRejectsOriginFormRequestWithoutExplicitHostPort() {
        let localhostWithoutPort = """
        GET /fly?msg=MissingPort&skin=rocket HTTP/1.1\r
        Host: localhost\r
        \r

        """
        let numericLoopbackWithoutPort = """
        GET /fly?msg=MissingPort&skin=rocket HTTP/1.1\r
        Host: 127.0.0.1\r
        \r

        """

        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(localhostWithoutPort, port: 9999), .unsupported)
        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(numericLoopbackWithoutPort, port: 9999), .unsupported)
    }

    func testRejectsHTTP11RequestsMissingHostHeader() {
        XCTAssertEqual(
            LocalTriggerHTTPRequestParser.parse("GET /fly?msg=NoHost&skin=rocket HTTP/1.1\r\n\r\n", port: 9999),
            .unsupported
        )
        XCTAssertEqual(
            LocalTriggerHTTPRequestParser.parse("OPTIONS /fly HTTP/1.1\r\nOrigin: https://claude.ai\r\n\r\n", port: 9999),
            .unsupported
        )
    }

    func testRejectsMalformedHeaderFieldLinesBeforeTriggering() {
        let whitespaceBeforeColon = """
        GET /fly?msg=BadHeader&skin=rocket HTTP/1.1\r
        Host : localhost:9999\r
        \r

        """
        let missingColonHeader = """
        GET /fly?msg=BadHeader&skin=rocket HTTP/1.1\r
        Host: localhost:9999\r
        X-FlyBy-Malformed\r
        \r

        """
        let invalidHeaderNameToken = """
        GET /fly?msg=BadHeader&skin=rocket HTTP/1.1\r
        Host: localhost:9999\r
        Bad(Header: value\r
        \r

        """

        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(whitespaceBeforeColon, port: 9999), .unsupported)
        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(missingColonHeader, port: 9999), .unsupported)
        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(invalidHeaderNameToken, port: 9999), .unsupported)
    }

    func testRejectsAbsoluteNonLoopbackFlyRequestTarget() {
        let request = """
        GET http://example.com/fly?msg=Nope&skin=rocket HTTP/1.1\r
        Host: example.com\r
        \r

        """

        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(request, port: 9999), .unsupported)
    }

    func testRejectsAbsoluteTargetsWithNonHTTPSchemes() {
        XCTAssertEqual(
            LocalTriggerHTTPRequestParser.parse("GET ftp://localhost/fly?msg=Nope&skin=rocket HTTP/1.1\r\n\r\n", port: 9999),
            .unsupported
        )
        XCTAssertEqual(
            LocalTriggerHTTPRequestParser.parse("OPTIONS ws://localhost/fly HTTP/1.1\r\n\r\n", port: 9999),
            .unsupported
        )
    }

    func testRejectsAmbiguousTargetsBetweenOriginFormAndAbsoluteForm() {
        let missingAuthority = """
        GET http:/fly?msg=MissingAuthority&skin=rocket HTTP/1.1\r
        Host: localhost:9999\r
        \r

        """
        let networkPathWithoutScheme = """
        GET //localhost:9999/fly?msg=NetworkPath&skin=rocket HTTP/1.1\r
        Host: localhost:9999\r
        \r

        """

        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(missingAuthority, port: 9999), .unsupported)
        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(networkPathWithoutScheme, port: 9999), .unsupported)
    }

    func testRejectsRequestTargetsWithUserInfoOrFragments() {
        let absoluteTargetWithUserInfo = """
        GET http://token@localhost:9999/fly?msg=UserInfo&skin=rocket HTTP/1.1\r
        Host: localhost:9999\r
        \r

        """
        let absoluteTargetWithFragment = """
        GET http://localhost:9999/fly?msg=Fragment&skin=rocket#ignored HTTP/1.1\r
        Host: localhost:9999\r
        \r

        """
        let originFormTargetWithFragment = """
        GET /fly?msg=Fragment&skin=rocket#ignored HTTP/1.1\r
        Host: localhost:9999\r
        \r

        """

        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(absoluteTargetWithUserInfo, port: 9999), .unsupported)
        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(absoluteTargetWithFragment, port: 9999), .unsupported)
        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(originFormTargetWithFragment, port: 9999), .unsupported)
    }

    func testRejectionDiagnosticSanitizesRequestLineBeforeLogging() {
        let diagnostics = [
            LocalTriggerHTTPRejectionDiagnostic.summary(
                for: "GET http://token@localhost:9999/fly?msg=Secret&skin=rocket#frag HTTP/1.1"
            ),
            LocalTriggerHTTPRejectionDiagnostic.summary(
                for: "GET /fly?msg=Secret&skin=rocket#frag HTTP/1.1"
            )
        ]

        XCTAssertEqual(diagnostics, ["GET /fly", "GET /fly"])
        for diagnostic in diagnostics {
            XCTAssertFalse(diagnostic.contains("token"))
            XCTAssertFalse(diagnostic.contains("Secret"))
            XCTAssertFalse(diagnostic.contains("skin=rocket"))
            XCTAssertFalse(diagnostic.contains("#frag"))
        }
    }

    func testRejectsMalformedRequestLinesBeforeTriggering() {
        XCTAssertEqual(
            LocalTriggerHTTPRequestParser.parse("GET /fly?msg=Nope&skin=rocket\r\n\r\n", port: 9999),
            .unsupported
        )
        XCTAssertEqual(
            LocalTriggerHTTPRequestParser.parse("GET /fly?msg=Nope&skin=rocket NOTHTTP\r\n\r\n", port: 9999),
            .unsupported
        )
        XCTAssertEqual(
            LocalTriggerHTTPRequestParser.parse("GET /fly?msg=Nope&skin=rocket HTTP/1.1 EXTRA\r\n\r\n", port: 9999),
            .unsupported
        )
        XCTAssertEqual(
            LocalTriggerHTTPRequestParser.parse("GET /fly?msg=Nope&skin=rocket HTTP/banana\r\n\r\n", port: 9999),
            .unsupported
        )
        XCTAssertEqual(
            LocalTriggerHTTPRequestParser.parse("GET  /fly?msg=Nope&skin=rocket HTTP/1.1\r\nHost: localhost:9999\r\n\r\n", port: 9999),
            .unsupported
        )
        XCTAssertEqual(
            LocalTriggerHTTPRequestParser.parse(" GET /fly?msg=Nope&skin=rocket HTTP/1.1\r\nHost: localhost:9999\r\n\r\n", port: 9999),
            .unsupported
        )
        XCTAssertEqual(
            LocalTriggerHTTPRequestParser.parse("GET /fly?msg=Nope&skin=rocket HTTP/1.1 \r\nHost: localhost:9999\r\n\r\n", port: 9999),
            .unsupported
        )
    }

    func testParsesOPTIONSFlyAsPreflightWithoutLaunching() {
        let request = """
        OPTIONS /fly HTTP/1.1\r
        Host: localhost:9999\r
        Origin: https://claude.ai\r
        Access-Control-Request-Method: GET\r
        \r

        """

        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(request, port: 9999), .preflight)
    }

    func testRejectsPreflightRequestsForUnsupportedOrMissingRequestedMethods() {
        let postPreflight = """
        OPTIONS /fly HTTP/1.1\r
        Host: localhost:9999\r
        Origin: https://claude.ai\r
        Access-Control-Request-Method: POST\r
        \r

        """
        let missingRequestedMethod = """
        OPTIONS /fly HTTP/1.1\r
        Host: localhost:9999\r
        Origin: https://claude.ai\r
        \r

        """

        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(postPreflight, port: 9999), .unsupported)
        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(missingRequestedMethod, port: 9999), .unsupported)
    }

    func testRejectsPreflightRequestsWithoutExactlyOneOriginHeader() {
        let missingOrigin = """
        OPTIONS /fly HTTP/1.1\r
        Host: localhost:9999\r
        Access-Control-Request-Method: GET\r
        \r

        """
        let duplicateOrigin = """
        OPTIONS /fly HTTP/1.1\r
        Host: localhost:9999\r
        Origin: https://claude.ai\r
        Origin: https://example.com\r
        Access-Control-Request-Method: GET\r
        \r

        """

        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(missingOrigin, port: 9999), .unsupported)
        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(duplicateOrigin, port: 9999), .unsupported)
    }

    func testRejectsPreflightRequestsWithInvalidOrNonWebOrigins() {
        let invalidOrigin = """
        OPTIONS /fly HTTP/1.1\r
        Host: localhost:9999\r
        Origin: not a url\r
        Access-Control-Request-Method: GET\r
        \r

        """
        let nonWebOrigin = """
        OPTIONS /fly HTTP/1.1\r
        Host: localhost:9999\r
        Origin: file:///Users/example/index.html\r
        Access-Control-Request-Method: GET\r
        \r

        """

        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(invalidOrigin, port: 9999), .unsupported)
        XCTAssertEqual(LocalTriggerHTTPRequestParser.parse(nonWebOrigin, port: 9999), .unsupported)
    }

    func testRejectsUnsupportedMethodAndPath() {
        XCTAssertEqual(
            LocalTriggerHTTPRequestParser.parse("POST /fly HTTP/1.1\r\n\r\n", port: 9999),
            .unsupported
        )
        XCTAssertEqual(
            LocalTriggerHTTPRequestParser.parse("GET /favicon.ico HTTP/1.1\r\n\r\n", port: 9999),
            .unsupported
        )
    }
}

import XCTest
@testable import PortPeek

final class ParsersTests: XCTestCase {
    func testLsof() {
        let out = "p100\ncnode\nLavinash\nf21\nn*:8080\nf22\nn[::1]:8080\np200\ncpostgres\nLavinash\nf5\nn127.0.0.1:5432\n"
        let ports = Parsers.listeningPorts(lsofOutput: out)
        XCTAssertEqual(ports.map(\.port), [5432, 8080])
        XCTAssertEqual(ports.last?.scope, "all interfaces")
        XCTAssertEqual(ports.first?.scope, "localhost only")
    }

    func testPs() {
        let rows = Parsers.processes(psOutput: "  316     1   0.1  20272 02-00:09:08 /usr/libexec/logd -x\n")
        XCTAssertEqual(rows.first?.name, "logd")
        XCTAssertEqual(rows.first?.rssKB, 20272)
    }

    func testTunnels() {
        let p = ProcRow(pid: 9, ppid: 1, cpu: 0, rssKB: 1, elapsed: "01:00", command: "/usr/bin/ssh -N -L 8080:db:5432 -i key user@bastion")
        let t = Parsers.tunnels(from: [p])
        XCTAssertEqual(t.first?.host, "user@bastion")
        XCTAssertEqual(t.first?.forwards, ["L 8080 → db:5432"])
    }
}

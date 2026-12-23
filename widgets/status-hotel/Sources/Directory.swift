import Foundation

struct Room: Identifiable {
    let id: Int
    let name, meaning, retry: String
    let related: [Int]
    let aliases: String
    var floor: Int { id / 100 }
    var cause: String {
        if id == 511 { return "Server (network)" }
        if id == 421 { return "Caller / routing" }
        return floor == 4 ? "Caller" : floor == 5 ? "Server" : "Neither · no error"
    }
    static let floors = ["", "Informational", "Success", "Redirection", "Client error", "Server error"]
    static func find(_ query: String) -> [Room] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return all }
        let terms = q.split(whereSeparator: { $0.isWhitespace })
        return all.filter { r in
            let words = "\(r.name) \(r.meaning) \(r.aliases) \(floors[r.floor]) \(r.floor)xx".lowercased()
            return terms.allSatisfy { t in
                t.allSatisfy(\.isNumber) ? String(r.id).hasPrefix(t) : words.contains(t)
            }
        }
    }
    static func get(_ n: Int?) -> Room? { all.first { $0.id == n } }
    static let all: [Room] = records.split(separator: "\n").compactMap { row in
        let p = row.components(separatedBy: "|")
        guard p.count >= 5, let n = Int(p[0]) else { return nil }
        return Room(id:n, name:p[1], meaning:p[2], retry:p[3], related:p[4].split(separator:" ").compactMap { Int($0) }, aliases:p.count > 5 ? p[5] : "")
    }
    private static let records = """
100|Continue|The headers look good so far.|Send the body, don’t restart.|102 417
101|Switching Protocols|The server agreed to switch protocols.|Continue with the new protocol.|100 426
102|Processing|Work is still underway (legacy status).|Wait for the final response.|100 202
103|Early Hints|The server sent links ahead of its final answer.|Wait for the final response.|100 102
104|Upload Resumption Supported|This upload can resume if interrupted (temporary code).|Continue the upload.|100 206
200|OK|The request succeeded.|No need to repeat it.|201 204
201|Created|The request created a new resource.|No, you might create a duplicate.|200 202
202|Accepted|Work was accepted but may not be finished.|Check the status link if supplied.|201 102
203|Non-Authoritative Information|A proxy changed the original response content.|No routine retry.|200 206
204|No Content|The request succeeded with no body to return.|No need to repeat it.|200 205
205|Reset Content|The action succeeded and the form should reset.|Reset the view, don’t resend.|204 200
206|Partial Content|Only the requested range was returned.|Fetch other ranges as needed.|200 416
207|Multi-Status|The body lists individual operation results.|Check each result before retrying.|208 424|webdav
208|Already Reported|This item was already listed in a multi-status response.|Use the earlier result.|207 508|webdav
226|IM Used|The server applied instance manipulations such as a delta.|Use the result if supported.|200 206
300|Multiple Choices|Several versions are available.|Choose a listed target.|301 302
301|Moved Permanently|The resource has a new permanent address.|Use Location. POST may become GET.|308 302
302|Found|The resource is temporarily at another address.|Follow Location. POST may become GET.|307 303
303|See Other|A different address holds the result.|Fetch Location with GET.|302 307
304|Not Modified|Your cached copy is still valid.|Reuse the cached response.|200 412|cache
305|Use Proxy|This deprecated code directed clients to a proxy.|Don’t switch proxies automatically.|302 407
306|(Unused)|This former redirect code is reserved.|No standard action.|305 307
307|Temporary Redirect|The address changed temporarily and the method stays the same.|Follow Location with the same method and body if safe.|302 308
308|Permanent Redirect|The address changed permanently and the method stays the same.|Use the new URL with the same method and body if safe.|301 307
400|Bad Request|The server couldn’t process the request as sent.|Fix the request format first.|422 415
401|Unauthorized|Valid sign-in credentials are missing or invalid.|Send valid credentials for the challenge.|403 407|authentication login token
402|Payment Required|Reserved for future use with no standard payment flow.|Check the service’s own rules.|401 403
403|Forbidden|The server understood the request but refuses access.|Check permissions. The same credentials may never work.|401 404|authorization denied
404|Not Found|The resource wasn’t found or its existence is hidden.|Check the URL before trying again.|410 403
405|Method Not Allowed|This resource doesn’t support the requested method.|Choose a method listed in Allow.|501 403
406|Not Acceptable|No available version fits the caller’s preferences.|Relax the Accept headers.|415 300
407|Proxy Authentication Required|The proxy needs valid credentials.|Authenticate with the proxy first.|401 511
408|Request Timeout|The server didn’t receive the whole request in time.|Try a fresh connection if safe to repeat.|504 400
409|Conflict|The operation clashes with the current resource state.|Resolve the conflict before resending.|412 422
410|Gone|The resource is likely gone for good.|Look for a replacement address.|404 301
411|Length Required|The server requires an explicit body length.|Include a correct Content-Length.|413 400
412|Precondition Failed|A condition in the request did not match.|Refresh the resource and check your conditions.|428 409
413|Content Too Large|The request body exceeds the server’s limit.|Shrink it or honor Retry-After if temporary.|414 431|payload entity too large
414|URI Too Long|The target address is too long.|Shorten the URL.|413 431
415|Unsupported Media Type|The server can’t handle this body format or encoding.|Correct the body and Content-Type.|406 422
416|Range Not Satisfiable|The requested range can’t be served.|Correct or remove the Range header.|206 400
417|Expectation Failed|The server can’t meet an Expect header requirement.|For 100-continue, try without that expectation.|100 400
418|(Unused)|Reserved as a nod to the “I’m a teapot” joke.|No standard retry behavior.|400 501|coffee teapot i'm a teapot
421|Misdirected Request|This connection reached the wrong server for the target.|Try a different connection.|400 502
422|Unprocessable Content|The format is valid but the instructions don’t make sense.|Correct the field values or instructions.|400 409|entity validation
423|Locked|A lock prevents changes to this resource.|Supply the lock token or wait for release.|409 424|webdav
424|Failed Dependency|A required operation failed first.|Fix the original failure first.|423 207|webdav
425|Too Early|The server won’t risk replaying early data.|Wait for the handshake and resend without early data.|409 503
426|Upgrade Required|The server requires a different protocol.|Use a supported protocol from Upgrade.|101 505
428|Precondition Required|The server requires a conditional request.|Add the requested condition, such as If-Match.|412 409
429|Too Many Requests|The caller hit a rate limit.|Honor Retry-After or back off before retrying.|503 403|throttle
431|Request Header Fields Too Large|One header or the full header set is too large.|Reduce headers or cookies first.|413 414
451|Unavailable For Legal Reasons|A legal restriction blocks access.|Repeating won’t lift the restriction.|403 410
500|Internal Server Error|An unexpected server failure stopped the request.|Check for side effects. Back off if safe to repeat.|502 503
501|Not Implemented|The server lacks a required capability.|Use a supported feature instead.|405 505
502|Bad Gateway|A gateway received an invalid upstream response.|Back off and retry only if safe to repeat.|504 503
503|Service Unavailable|The service is temporarily busy or under maintenance.|If safe, honor Retry-After or back off.|429 502
504|Gateway Timeout|The gateway waited too long for an upstream answer.|Check whether work finished before repeating.|408 502
505|HTTP Version Not Supported|The server rejects this major HTTP version.|Use a supported version.|426 501
506|Variant Also Negotiates|A server configuration error causes circular negotiation.|Wait for the server configuration to change.|500 508
507|Insufficient Storage|The server lacks space to complete the operation.|Wait for free space and a new user request.|503 413|webdav
508|Loop Detected|The server found a loop while processing resources.|Fix the loop before resending.|506 208|webdav
510|Not Extended|The server required extensions to the request (obsolete).|Check the service requirements first.|501 426
511|Network Authentication Required|The network requires sign-in before granting access.|Sign in to the network first.|407 401|captive portal
"""
}
